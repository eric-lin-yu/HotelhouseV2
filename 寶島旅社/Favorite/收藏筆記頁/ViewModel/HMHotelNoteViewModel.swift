//
//  HMHotelNoteViewModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/4.
//  Copyright © 2026 Eric Lin. All rights reserved.

import UIKit

// MARK: - HMHotelNoteViewModelDelegate
@MainActor
protocol HMHotelNoteViewModelDelegate: AnyObject {
    /// 展開或收合後通知表格插入及移除列。
    func hotelNoteRowsDidUpdate(inserted: [IndexPath], removed: [IndexPath], scrollTo: IndexPath)
    /// 自動儲存狀態改變，由頁面顯示狀態及重試入口。
    func hotelNoteSaveStateDidUpdate(message: String, failed: Bool)
    /// 指定列的顯示資料改變，只更新可見 Cell。
    func hotelNoteContentDidUpdate(indexes: [IndexPath], updatesHeight: Bool)
}

// MARK: - TableView ViewRowModel
struct HMHotelNoteViewModelTableViewRowModel {
    var cellType: Int = 0
    var cellModel: Any?
}

// MARK: - HMHotelNoteViewModelCellType
enum HMHotelNoteViewModelCellType: Int {
    /// 照片牆
    case photos
    /// 評分
    case rating
    /// 筆記
    case note
    /// 標籤
    case tags
    /// 住宿資訊
    case staySummary

    // 縮合欄位
    /// 入住日期
    case date
    /// 住宿幾晚
    case nights
    /// 總花費
    case cost
    /// 房型
    case room
    /// 同行者
    case companion
    /// 展開後的住宿欄位順序。
    static let stayFields: [Self] = [.date, .nights, .cost, .room, .companion]

    var title: String {
        switch self {
        case .date:
            return "入住日期"
        case .nights:
            return "住宿晚數"
        case .cost:
            return "總花費（NT$）"
        case .room:
            return "房型"
        case .companion:
            return "同行者"
        default:
            return ""
        }
    }
}

/// 筆記編輯狀態唯一來源，集中處理自動儲存與顯示資料。
@MainActor
final class HMHotelNoteViewModel {

    /// Cell 模組
    private var contents: [HMHotelNoteViewModelTableViewRowModel] = []

    let title: String
    let subtitle: String

    weak var delegate: HMHotelNoteViewModelDelegate?

    private(set) var isLoadingPhotos = false
    private(set) var isStayExpanded = false

    private let noteStore: HMHotelNoteStore
    private let photoStore: HMNotePhotoStore
    private var debounceTask: Task<Void, Never>?
    private var saveTask: Task<Void, Error>?
    private var editVersion = 0
    private var savedVersion = 0
    private var committedPhotoNames: Set<String>

    private(set) var nights: Int?
    private(set) var companion = ""
    private(set) var costText: String
    private(set) var tagInput = ""

    /// 組合已填寫的住宿摘要；沒有內容時回傳「選填」。
    private func makeStaySummary() -> String {
        var parts: [String] = []
        if let date = self.draft.checkInDate { parts.append(Self.dateFormatter.string(from: date)) }
        if let nights = self.nights { parts.append("\(nights) 晚") }
        if let cost = self.draft.costMinorUnits {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.maximumFractionDigits = 2
            parts.append("NT$" + (formatter.string(from: NSNumber(value: Double(cost) / 100)) ?? ""))
        }
        if parts.isEmpty {
            parts = [self.draft.roomType, self.companion].filter { !$0.isEmpty }
        }
        return parts.isEmpty ? "選填" : parts.joined(separator: "・")
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "yyyy/MM/dd"
        return formatter
    }()

    private(set) var photos: [HMHotelNotePhoto]
    static let maximumPhotos = 9
    var remainingPhotoCount: Int {
        max(0, Self.maximumPhotos - self.photos.count)
    }

    private(set) var draft: HMHotelNote

    init(hotel: Hotel, note: HMHotelNote, noteStore: HMHotelNoteStore, photoStore: HMNotePhotoStore) {
        precondition(hotel.id == note.hotelID, "筆記與旅宿識別必須一致")
        let item = HMCollectionItem(hotel: hotel, note: note, collectedAt: nil)
        self.title = item.displayName
        self.subtitle = [item.region, hotel.town ?? "", item.typeTitle]
            .filter { !$0.isEmpty }.joined(separator: "・")
        self.noteStore = noteStore
        self.photoStore = photoStore
        self.committedPhotoNames = Set(note.photoFileNames)
        self.nights = note.nights
        self.companion = note.companion
        self.draft = note
        self.photos = note.photoFileNames.map { HMHotelNotePhoto(id: $0, image: nil) }
        self.costText = note.costMinorUnits.map { NSDecimalNumber(value: $0).dividing(by: 100).stringValue } ?? ""
        self.buildViewModel()
    }

    /// 加入已縮圖的照片並排入自動儲存。
    func setPhotoAdded(_ image: UIImage) {
        guard self.remainingPhotoCount > 0 else { return }
        self.photos.append(HMHotelNotePhoto(id: UUID().uuidString + ".jpg", image: image))
        self.syncPhotoOrder()
        self.updateContents(cellTypes: [.photos])
        self.scheduleSave()
    }

    /// 補上既有檔案影像；以穩定識別尋找，避免非同步載入套到其他照片。
    func setPhotoLoaded(id: String, image: UIImage?) {
        guard let index = self.photos.firstIndex(where: { $0.id == id }) else { return }
        self.photos[index].image = image
        self.updateContents(cellTypes: [.photos])
    }

    /// 移除編輯中的照片，不在尚未儲存時刪除原始檔案。
    func setPhotoRemoved(id: String) {
        self.photos.removeAll { $0.id == id }
        self.syncPhotoOrder()
        self.updateContents(cellTypes: [.photos])
        self.scheduleSave()
    }

    /// 照片陣列不包含新增格；index 0 對應 UI 的 index 1（封面）。
    /// - Parameter updatesDisplay: 拖曳排序由 CollectionView 完成動畫時傳入 false，避免中途重新載入。
    func setPhotoMoved(id: String, to index: Int, updatesDisplay: Bool = true) {
        guard let source = self.photos.firstIndex(where: { $0.id == id }),
              self.photos.indices.contains(index) else { return }
        let photo = self.photos.remove(at: source)
        self.photos.insert(photo, at: index)
        self.syncPhotoOrder()
        self.updateContents(cellTypes: [.photos], notifiesDelegate: updatesDisplay)
        self.scheduleSave()
    }

    /// 更新照片載入狀態並通知照片列。
    func setPhotosLoading(_ isLoading: Bool) {
        self.isLoadingPhotos = isLoading
        self.updateContents(cellTypes: [.photos])
    }

    /// 選取同一顆星取消評分，其餘更新為指定的 1 至 5 星。
    func setRating(_ rating: Int) {
        guard (1...5).contains(rating) else { return }
        self.draft.rating = self.draft.rating == rating ? nil : rating
        self.updateContents(cellTypes: [.rating])
        self.scheduleSave()
    }

    /// 保留原始輸入與換行，同步 RowModel，不觸發表格重新載入。
    func setText(_ text: String) {
        self.draft.text = text
        self.updateContents(cellTypes: [.note], notifiesDelegate: false)
        self.scheduleSave()
    }
    /// 重建展開後的 contents，再通知表格精準插入或移除住宿欄位。
    func setStayExpanded() {
        let oldCount = self.contents.count
        self.isStayExpanded.toggle()

        self.buildViewModel()

        let newCount = self.contents.count
        let indexes = (min(oldCount, newCount)..<max(oldCount, newCount)).map { IndexPath(row: $0, section: 0) }

        self.delegate?.hotelNoteRowsDidUpdate(inserted: self.isStayExpanded ? indexes : [],
                                              removed: self.isStayExpanded ? [] : indexes,
                                              scrollTo: IndexPath(row: newCount - 1, section: 0))
        self.updateContents(cellTypes: [.staySummary])
    }

    /// 保留尚未送出的標籤輸入，避免 Cell 重用遺失文字。
    func setTagInput(_ text: String) { self.tagInput = text }

    /// 加入去除空白且不重複的標籤。
    func setTagAdded() {
        let tag = self.tagInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tag.isEmpty else { return }

        if !self.draft.tags.contains(tag) {
            self.draft.tags.insert(tag, at: 0)
        }

        self.tagInput = ""
        self.updateContents(cellTypes: [.tags])
        self.scheduleSave()
    }

    /// 移除指定標籤。
    func setTagRemoved(_ tag: String) {
        self.draft.tags.removeAll { $0 == tag }
        self.updateContents(cellTypes: [.tags])
        self.scheduleSave()
    }

    /// 更新日期；nil 代表清除選填內容。
    func setCheckInDate(_ date: Date?) {
        self.draft.checkInDate = date
        self.updateContents(cellTypes: [.date, .staySummary])
        self.scheduleSave()
    }

    /// 0 晚表示未填，其餘限制為 1 至 365 晚。
    func setNights(_ value: Int) {
        self.nights = value > 0 ? min(value, 365) : nil
        self.draft.nights = self.nights
        self.updateContents(cellTypes: [.nights, .cost, .staySummary])
        self.scheduleSave()
    }

    /// 保存欄位輸入；金額最多兩位小數，無效輸入不轉成有效金額。
    func setStayText(_ text: String, field: HMHotelNoteViewModelCellType) {
        switch field {
        case .cost:
            self.costText = text
            self.draft.costMinorUnits = text.hmAmountMinorUnits()
        case .room:
            self.draft.roomType = text
        case .companion:
            self.companion = text
            self.draft.companion = text
        default:
            return
        }
        self.updateContents(cellTypes: [field, .staySummary])
        self.scheduleSave()
    }

    /// 建立不含 ViewModel 參考的欄位顯示資料。
    func stayValue(for field: HMHotelNoteViewModelCellType) -> String {
        switch field {
        case .date:
            return self.draft.checkInDate.map(Self.dateFormatter.string(from:)) ?? ""
        case .nights:
            return self.nights.map { "\($0) 晚" } ?? "選填"
        case .cost:
            return self.costText
        case .room:
            return self.draft.roomType
        case .companion:
            return self.companion
        default:
            return ""
        }
    }

    var costError: String? {
        !self.costText.isEmpty && self.draft.costMinorUnits == nil ? "請輸入有效金額，最多兩位小數" : nil
    }
}

// MARK: - TableView ViewModel Getter
extension HMHotelNoteViewModel {

    func numberOfRowsInSection() -> Int {
        return self.contents.count
    }

    func rowModelAtIndexPath(_ indexPath: IndexPath) -> HMHotelNoteViewModelTableViewRowModel? {
        if indexPath.section == 0, self.contents.indices.contains(indexPath.row) {
            return self.contents[indexPath.row]
        }
        return nil
    }

    func indexPathWithCellType(_ type: Int) -> IndexPath? {
        if let index = self.contents.firstIndex(where: { $0.cellType == type }) {
            return IndexPath(row: index, section: 0)
        }
        return nil
    }
}

// MARK: - Private
extension HMHotelNoteViewModel {
    /// 依目前展開狀態建立表格內容，顯示資料統一由 createViewModel 產生。
    private func buildViewModel() {
        self.contents = [.rating, .photos, .note, .tags, .staySummary].map {
            self.createViewModel($0)
        }

        if self.isStayExpanded {
            self.contents += HMHotelNoteViewModelCellType.stayFields.map { self.createViewModel($0) }
        }
    }

    /// 建立指定 Cell 的詳細資料；住宿欄位由 field 區分。
    private func createViewModel(_ cellType: HMHotelNoteViewModelCellType) -> HMHotelNoteViewModelTableViewRowModel {
        let model: Any
        switch cellType {
        case .rating:
            let cellModel = HMHotelNoteRatingCellModel()
            cellModel.rating = self.draft.rating ?? 0
            model = cellModel

        case .photos:
            let cellModel = HMHotelNotePhotosCellModel()
            cellModel.photos = self.photos
            cellModel.isLoading = self.isLoadingPhotos
            model = cellModel

        case .note:
            let cellModel = HMHotelNoteTextCellModel()
            cellModel.noteText = self.draft.text
            model = cellModel

        case .tags:
            let cellModel = HMHotelNoteTagsCellModel()
            cellModel.tags = self.draft.tags
            model = cellModel

        case .staySummary:
            let cellModel = HMHotelNoteStaySummaryCellModel()
            cellModel.summary = self.makeStaySummary()
            cellModel.isExpanded = self.isStayExpanded
            model = cellModel

        case .date, .nights, .cost, .room, .companion:
            let cellModel = HMHotelNoteStayFieldCellModel()
            cellModel.field = cellType
            cellModel.value = self.stayValue(for: cellType)
            cellModel.date = self.draft.checkInDate
            cellModel.nights = self.nights
            cellModel.error = cellType == .cost ? self.costError : nil
            cellModel.costMinorUnits = self.draft.costMinorUnits
            model = cellModel
        }
        return HMHotelNoteViewModelTableViewRowModel(cellType: cellType.rawValue, cellModel: model)
    }

    /// 同步指定型別的 RowModel；輸入文字及拖曳排序可只更新資料、不刷新畫面。
    private func updateContents(cellTypes: [HMHotelNoteViewModelCellType], notifiesDelegate: Bool = true) {
        var indexes: [IndexPath] = []

        for index in self.contents.indices {
            guard let type = HMHotelNoteViewModelCellType(rawValue: self.contents[index].cellType),
                  cellTypes.contains(type) else { continue }
            self.contents[index] = self.createViewModel(type)
            indexes.append(IndexPath(row: index, section: 0))
        }

        if notifiesDelegate, !indexes.isEmpty {
            self.delegate?.hotelNoteContentDidUpdate(indexes: indexes,
                                                     updatesHeight: cellTypes.contains(.tags) || cellTypes.contains(.cost))
        }
    }

    /// 草稿僅記錄有序檔名，圖片不放入資料庫。
    private func syncPhotoOrder() {
        self.draft.photoFileNames = self.photos.map(\.id)
    }
}

// MARK: - 自動儲存
extension HMHotelNoteViewModel {
    /// 停頓半秒後儲存；連續輸入只保留最後一次排程。
    private func scheduleSave() {
        self.editVersion += 1
        self.debounceTask?.cancel()
        self.delegate?.hotelNoteSaveStateDidUpdate(message: "尚未儲存", failed: false)
        self.debounceTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            guard let self else { return }
            do { try await self.flushPendingSave() } catch { /* 狀態由 flushPendingSave 回報。 */ }
        }
    }

    /// 離頁及進入背景時跳過 debounce，等待所有編輯提交；錯誤保留草稿供重試。
    func flushPendingSave() async throws {
        self.debounceTask?.cancel()
        self.debounceTask = nil
        if let saveTask { return try await saveTask.value }
        guard self.savedVersion != self.editVersion else { return }
        let task = Task { try await self.savePendingChanges() }
        self.saveTask = task
        defer { self.saveTask = nil }
        do {
            try await task.value
        } catch {
            self.delegate?.hotelNoteSaveStateDidUpdate(message: "儲存失敗，點此重試", failed: true)
            throw error
        }
    }

    /// 序列化寫入；等待照片期間的新輸入以另一版本提交，不覆蓋使用者剛輸入的內容。
    private func savePendingChanges() async throws {
        while self.savedVersion != self.editVersion {
            guard self.costError == nil else { throw HMHotelNoteStore.StoreError.invalidCost }
            self.delegate?.hotelNoteSaveStateDidUpdate(message: "儲存中…", failed: false)
            let version = self.editVersion
            let snapshot = self.draft
            let newPhotos = self.photos.filter { !self.committedPhotoNames.contains($0.id) }
            do {
                try await self.photoStore.persistPhotos(newPhotos)
                let saved = try self.noteStore.save(snapshot)
                self.draft.revision = saved.revision
                self.draft.createdAt = saved.createdAt
                self.draft.updatedAt = saved.updatedAt
                self.committedPhotoNames = Set(saved.photoFileNames)
                self.savedVersion = version
            } catch {
                try? self.photoStore.discardUncommittedPhotos(newPhotos.map(\.id))
                throw error
            }
            // 清理失敗仍保留 Realm 佇列，不能將已成功的筆記提交回報成失敗。
            try? self.photoStore.removePendingPhotos()
        }
        self.delegate?.hotelNoteSaveStateDidUpdate(message: "已自動儲存", failed: false)
    }
}
