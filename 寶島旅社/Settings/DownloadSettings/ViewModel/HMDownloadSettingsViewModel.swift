//
//  HMDownloadSettingsViewModel.swift
//  寶島旅社
//
//  Created by Eric Lin on 2026/12/06.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit

@MainActor
protocol HMDownloadSettingsViewModelDelegate: AnyObject {
    /// 更新下載進行中狀態（可用於顯示或隱藏載入指示器、鎖定操作按鈕）
    /// - Parameter isProcessing: 是否正在處理下載中
    func setDownloadProcessing(_ isProcessing: Bool)
    
    /// 通知畫面重新載入列表或設定資料
    func reloadData()
    
    /// 通知下載或相關操作發生錯誤
    /// - Parameter error: 發生的錯誤物件
    func viewModelDidFail(_ error: Error)
    
    /// 通知移除離線資料已成功完成
    func offlineRemovalDidSucceed()
    
    /// 通知下載流程已完成
    /// - Parameter isAlreadyLatest: 若目前內容已是最新版本、無需重新下載則為 `true`，否則為 `false`
    func onDownloadSuccess(isAlreadyLatest: Bool)
}

struct HMDownloadSettingsViewModelTableViewSectionModel {
    var sectionType: HMDownloadSettingsViewModelSectionType
    var title: String
    var rows: [HMDownloadSettingsViewModelTableViewRowModel]
}

// MARK: - TableView ViewRowModel
struct HMDownloadSettingsViewModelTableViewRowModel {
    var cellType: Int = 0
    var cellModel: Any?
}

// MARK: - HMSettingsViewModelSectionType
enum HMDownloadSettingsViewModelSectionType: Int {
    /// 離線資料
    case download
}

// MARK: - HMSettingsViewModelCellType
enum HMDownloadSettingsViewModelCellType: Int {
    /// 已下載的旅宿總筆數
    case cacheHotelCount
    
    /// 下載／更新離線資料
    case downloadData
  
    /// 移除離線資料
    case removeOfflineData
}

@MainActor
final class HMDownloadSettingsViewModel {

    private var sections: [HMDownloadSettingsViewModelTableViewSectionModel] = []

    weak var delegate: HMDownloadSettingsViewModelDelegate?
    
    private let manager: HotelDataManager
    private var refreshTask: Task<Void, Never>?
    private var operationTask: Task<Void, Never>?
    private var dataChangesTask: Task<Void, Never>?
    
    private var isDownloading = false

    init(manager: HotelDataManager) {
        self.manager = manager
        self.buildViewModel()
        self.dataChangesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmHotelDataDidChange) {
                guard !Task.isCancelled else { return }
                self?.self.buildViewModel()
                self?.self.delegate?.reloadData()
            }
        }
    }

    deinit {
        self.refreshTask?.cancel()
        self.dataChangesTask?.cancel()
        self.operationTask?.cancel()
    }

    /// 讀取離線檔案資訊，不觸發下載。
    func refresh() {
        self.buildViewModel()
        self.delegate?.reloadData()
        self.refreshTask?.cancel()
        self.refreshTask = Task { [weak self, manager = self.manager] in
            await manager.refreshOfflineMetadata()
            guard !Task.isCancelled, let self else { return }
            self.buildViewModel()
            self.delegate?.reloadData()
        }
    }

    /// 離線檔案的更新日期與來源。
    var hotelDataDescription: String {
        let manager = self.manager
            let date = manager.offlineUpdateDate?.formatDateToYearMonthDay() ?? "尚未下載"
            let source = manager.usesOfflineData ? "已下載離線資料" : "尚未下載離線資料"
            return "更新日期：\(date)\n使用來源：\(source)"
    }

    /// 移除離線檔案並更新畫面，操作期間阻擋重複下載或刪除。
    func removeOfflineData() {
        guard !self.isDownloading else { return }
        self.isDownloading = true
        self.buildViewModel()
        self.delegate?.reloadData()
        self.delegate?.setDownloadProcessing(true)
        self.operationTask = Task { [weak self, manager = self.manager] in
            defer {
                self?.isDownloading = false
                self?.buildViewModel()
                self?.delegate?.reloadData()
                self?.delegate?.setDownloadProcessing(false)
            }
            do {
                try await manager.removeOfflineData()
                guard !Task.isCancelled else { return }
                self?.delegate?.offlineRemovalDidSucceed()
            } catch {
                guard !Task.isCancelled else { return }
                self?.delegate?.viewModelDidFail(error)
            }
        }
    }

    /// 下載並保存離線資料，成功後由資料管理器通知其他畫面。
    func fetchLatestData() {
        guard !self.isDownloading else { return }
        self.isDownloading = true
        self.buildViewModel()
        self.delegate?.reloadData()
        self.delegate?.setDownloadProcessing(true)
        self.operationTask = Task { [weak self, manager = self.manager] in
            defer {
                self?.isDownloading = false
                self?.buildViewModel()
                self?.delegate?.reloadData()
                self?.delegate?.setDownloadProcessing(false)
            }
            do {
                let alreadyLatest = try await manager.updateToLatest()

                guard !Task.isCancelled else { return }
                self?.buildViewModel()
                self?.delegate?.reloadData()
                self?.delegate?.onDownloadSuccess(isAlreadyLatest: alreadyLatest)
            } catch {
                self?.buildViewModel()
                self?.delegate?.reloadData()
                guard !Task.isCancelled else { return }
                self?.delegate?.viewModelDidFail(error)
            }
        }
    }
}

// MARK: - TableView ViewModel Getter
extension HMDownloadSettingsViewModel {
    func numberOfSections() -> Int {
        return self.sections.count
    }
    
    func numberOfRows(in section: Int) -> Int {
        return self.sections[section].rows.count
    }
    
    func sectionTitle(at section: Int) -> String {
        guard section < self.sections.count else { return "" }
        return self.sections[section].title
    }
    
    func rowModelAtIndexPath(_ indexPath: IndexPath) -> HMDownloadSettingsViewModelTableViewRowModel? {
        guard indexPath.section < self.sections.count,
              indexPath.row < self.sections[indexPath.section].rows.count else {
            return nil
        }
        return self.sections[indexPath.section].rows[indexPath.row]
    }
}

// MARK: - Private
extension HMDownloadSettingsViewModel {
    
    private func buildViewModel() {
        self.sections.removeAll()
        
        self.appendSection(.download, title: "離線資料", cellTypes: [.cacheHotelCount, .downloadData, .removeOfflineData])
    }
    
    /// 新增設定頁面的 Section 與其對應的 Cell ViewModel 列表。
    /// - Parameters:
    ///   - sectionType: Section 的類型分類（例如：`notificationsAndReminders`）。
    ///   - title: Section 的標題名稱。
    ///   - cellTypes: 該 Section 內包含的 Cell 類型陣列。若陣列為空則直接 Ignore 不處理。
    private func appendSection(_ sectionType: HMDownloadSettingsViewModelSectionType,
                               title: String,
                               cellTypes: [HMDownloadSettingsViewModelCellType]) {
        guard !cellTypes.isEmpty else { return }
        let rows = cellTypes.map {
            self.createViewModel($0)
        }
        self.sections.append(HMDownloadSettingsViewModelTableViewSectionModel(sectionType: sectionType, title: title, rows: rows))
    }
    
    private func createViewModel(_ cellType: HMDownloadSettingsViewModelCellType) -> HMDownloadSettingsViewModelTableViewRowModel {
        let model: Any
        
        switch cellType {
        case .cacheHotelCount:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "已下載的旅宿筆數"
            cellModel.rightText = "\(self.manager.offlineHotelCount) 間"
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .downloadData:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "下載／更新離線資料"
            cellModel.rightText = self.isDownloading ? "處理中…" : "離線使用"
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .removeOfflineData:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "移除離線資料"
            cellModel.cellStyle = .arrow
            model = cellModel

        }
        return HMDownloadSettingsViewModelTableViewRowModel(cellType: cellType.rawValue, cellModel: model)
    }
}
