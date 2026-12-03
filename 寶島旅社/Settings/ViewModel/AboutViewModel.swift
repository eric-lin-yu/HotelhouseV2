//
//  AboutViewModel.swift
//  寶島旅社
//
//  Created by Eric Lin on 2026/1/6.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit
import CoreLocation

// MARK: - TableView RowModel
struct AboutViewRowModel {
    let type: AboutViewRowType
    let subtitle: String
    let isClickable: Bool
    var iconName: String? = nil

    /// 將設定列內容轉為左右排列的共用 Cell 模型。
    var cellModel: HMSettingTableViewCellModel {
        let model = HMSettingTableViewCellModel()
        model.titleText = self.type.title
        model.titleTextColor = .label
        model.rightText = self.subtitle
        model.cellStyle = self.isClickable ? .arrow : .info
        return model
    }
}

@MainActor
protocol AboutViewModelDelegate: AnyObject {
    func reloadData()
    func viewModelDidFail(_ error: Error)
    func offlineRemovalDidSucceed()
    func onDownloadSuccess(isAlreadyLatest: Bool)
}

@MainActor
class AboutViewModel {
    
    private(set) var contents: [(section: AboutViewSectionType, rows: [AboutViewRowModel])] = []
    /// App 版本
    private let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    
    private(set) var syncState: DataSyncState = .checking
    
    private var serverUpdateTime: String?
    
    weak var delegate: AboutViewModelDelegate?
    
    private var dataChangesTask: Task<Void, Never>?

    deinit { self.dataChangesTask?.cancel() }

    let mapPreferences: HMMapPreferences
    let page: HMSettingsPage

    init(page: HMSettingsPage = .home, mapPreferences: HMMapPreferences = .shared) {
        self.mapPreferences = mapPreferences
        self.page = page
        self.buildViewModel()
        self.dataChangesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmHotelDataDidChange) {
                guard !Task.isCancelled else { return }
                self?.buildViewModel()
                self?.delegate?.reloadData()
            }
        }
    }

    /// 重新讀取本機資訊與權限，不因開啟設定而下載或要求授權。
    func refresh() {
        self.buildViewModel()
        self.delegate?.reloadData()
        Task { [weak self] in
            await HotelDataManager.shared.refreshOfflineMetadata()
            guard let self else { return }
            self.buildViewModel()
            self.delegate?.reloadData()
        }
    }

    /// 依設定頁面建立顯示資料。
    func buildViewModel() {
        let manager = HotelDataManager.shared
        switch self.page {
        case .home:
            self.contents = [
                (.permissions, [
                    AboutViewRowModel(type: .locationPermission,
                        subtitle: self.locationDescription, isClickable: true)
                ]),
                (.systemData, [
                    AboutViewRowModel(type: .appVersion, subtitle: self.appVersion, isClickable: false),
                    AboutViewRowModel(type: .apiSource, subtitle: "政府資料開放平臺", isClickable: true),
                    AboutViewRowModel(type: .hotelCount,
                        subtitle: "\(manager.totalCount) 間", isClickable: true)
                ]),
                (.assistance, [
                    AboutViewRowModel(type: .downloadSettings, subtitle: "離線旅宿資料", isClickable: true),
                    AboutViewRowModel(type: .mapSettings, subtitle: "搜尋範圍與旅店標記", isClickable: true)
                ])
            ]
        case .download:
            self.contents = [(.download, [
                AboutViewRowModel(type: .hotelCount, subtitle: "\(manager.offlineHotelCount) 間", isClickable: true),
                AboutViewRowModel(type: .downloadData, subtitle: self.isDownloading ? "處理中…" : "取得最新旅宿資料並啟用離線優先", isClickable: !self.isDownloading),
                AboutViewRowModel(type: .removeOfflineData, subtitle: "保留收藏、筆記與每日網路快取",
                    isClickable: !self.isDownloading && manager.usesOfflineData)
            ])]
        case .map:
            self.contents = [(.map, [
                AboutViewRowModel(type: .searchRadius, subtitle: self.mapPreferences.radius.title, isClickable: true),
                AboutViewRowModel(type: .pinStyle, subtitle: "一般旅店：\(self.mapPreferences.pinStyle.title)・收藏旅店：愛心", isClickable: true),
                AboutViewRowModel(type: .resetMap, subtitle: "中・1 公里／床鋪", isClickable: true)
            ])]
        }
    }

    /// 依頁面提供對應資料的更新日期與來源，避免離線筆數與線上資訊混用。
    var hotelDataDescription: String {
        let manager = HotelDataManager.shared
        if case .download = self.page {
            let date = manager.offlineUpdateDate?.formatDateToYearMonthDay() ?? "尚未下載"
            let source = manager.usesOfflineData ? "已下載離線資料" : "尚未下載離線資料"
            return "更新日期：\(date)\n使用來源：\(source)"
        }
        let date = manager.lastUpdateDate.formatDateToYearMonthDay() ?? "尚無資料"
        return "更新日期：\(date)\n使用來源：\(manager.dataSource.rawValue)"
    }

    /// 保存探索距離並刷新設定。
    /// - Parameter radius: 使用者選取的距離。
    func setMapRadius(_ radius: HMMapRadius) {
        self.mapPreferences.setRadius(radius)
        self.refresh()
    }

    /// 保存一般旅店標記並刷新設定。
    /// - Parameter style: 使用者選取的圖示。
    func setMapPinStyle(_ style: HMMapPinStyle) {
        self.mapPreferences.setPinStyle(style)
        self.refresh()
    }

    /// 還原地圖偏好。
    func resetMapPreferences() {
        self.mapPreferences.reset()
        self.refresh()
    }

    private var locationDescription: String {
        let state: String
        switch CLLocationManager().authorizationStatus {
        case .notDetermined: state = "尚未詢問"
        case .authorizedWhenInUse: state = "使用 App 期間允許"
        case .authorizedAlways: state = "永遠允許"
        case .denied: state = "已拒絕"
        case .restricted: state = "受系統限制"
        @unknown default: state = "未知狀態"
        }
        return state
    }

    /// 離線資料庫版本檢查
    func checkServerVersion() {
        HotelDataManager.shared.checkVersion { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .upToDate:
                self.syncState = .upToDate
            case .needUpdate:
                self.syncState = .needUpdate
            case .failure:
                self.syncState = .error
            }
            
            self.buildViewModel()
            self.delegate?.reloadData()
        }
    }
    
    private var isDownloading = false

    /// 移除離線檔案並更新畫面，操作期間阻擋重複下載或刪除。
    func removeOfflineData() {
        guard !self.isDownloading else { return }
        self.isDownloading = true
        self.buildViewModel()
        self.delegate?.reloadData()
        LoadingPageView.shard.show()
        Task {
            defer {
                self.isDownloading = false
                self.buildViewModel()
                self.delegate?.reloadData()
                LoadingPageView.shard.dismiss()
            }
            do {
                try await HotelDataManager.shared.removeOfflineData()
                self.delegate?.offlineRemovalDidSucceed()
            } catch {
                self.delegate?.viewModelDidFail(error)
            }
        }
    }

    /// 下載並保存離線資料，成功後由資料管理器通知其他畫面。
    func fetchLatestData() {
        guard !isDownloading else { return }
        isDownloading = true
        self.buildViewModel()
        self.delegate?.reloadData()
        LoadingPageView.shard.show()
        Task {
            defer {
                isDownloading = false
                self.buildViewModel()
                self.delegate?.reloadData()
                LoadingPageView.shard.dismiss()
            }
            do {
                let alreadyLatest = try await HotelDataManager.shared.updateToLatest()
                syncState = .upToDate
                buildViewModel()
                delegate?.reloadData()
                delegate?.onDownloadSuccess(isAlreadyLatest: alreadyLatest)
            } catch {
                syncState = .error
                buildViewModel()
                delegate?.reloadData()
                delegate?.viewModelDidFail(error)
            }
        }
    }
}

// MARK: - TableView ViewModel Getter
extension AboutViewModel {
    func numberOfSections() -> Int {
        return self.contents.count
    }
    
    func numberOfRows(in section: Int) -> Int {
        return self.contents[section].rows.count
    }
    
    func rowModel(at indexPath: IndexPath) -> AboutViewRowModel {
        return self.contents[indexPath.section].rows[indexPath.row]
    }
}

