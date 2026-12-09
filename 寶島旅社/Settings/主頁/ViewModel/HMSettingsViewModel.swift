//
//  HMSettingsViewModel.swift
//  寶島旅社
//
//  Created by Eric Lin on 2026/1/6.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit
import CoreLocation

@MainActor
protocol HMSettingsViewModelDelegate: AnyObject {
    func reloadData()
}

struct HMSettingsViewModelTableViewSectionModel {
    var sectionType: HMSettingsViewModelSectionType
    var title: String
    var rows: [HMSettingsViewModelTableViewRowModel]
}

// MARK: - TableView ViewRowModel
struct HMSettingsViewModelTableViewRowModel {
    var cellType: Int = 0
    var cellModel: Any?
}

// MARK: - HMSettingsViewModelSectionType
enum HMSettingsViewModelSectionType: Int {
    /// 裝置權限
    case permissions
    /// 系統資料
    case systemData
    /// 輔助使用
    case assistance
}

// MARK: - HMSettingsViewModelCellType
enum HMSettingsViewModelCellType: Int {
    /// 定位權限
    case locationPermission
    /// 相機權限
    case cameraPermission
    /// App 版本
    case appVersion
    /// 資料來源
    case apiSource
    /// 目前旅宿總筆數
    case hotelCount
    /// 下載設定
    case downloadSettings
    /// 地圖設定
    case mapSettings
}

@MainActor
final class HMSettingsViewModel {
    private var sections: [HMSettingsViewModelTableViewSectionModel] = []

    weak var delegate: HMSettingsViewModelDelegate?
    private var dataChangesTask: Task<Void, Never>?

    init() {
        self.buildViewModel()
        
        self.dataChangesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmHotelDataDidChange) {
                guard !Task.isCancelled else { return }
                self?.refresh()
            }
        }
    }

    deinit { self.dataChangesTask?.cancel() }

    /// 更新首頁權限狀態與目前使用的旅宿資訊。
    func refresh() {
        self.buildViewModel()
        self.delegate?.reloadData()
    }

    /// 目前使用資料的日期與來源。
    var hotelDataDescription: String {
        let manager = HotelDataManager.shared
        let date = manager.lastUpdateDate.formatDateToYearMonthDay() ?? "尚無資料"
        return "更新日期：\(date)\n使用來源：\(manager.dataSource.rawValue)"
    }
}
// MARK: - TableView ViewModel Getter
extension HMSettingsViewModel {
    func numberOfSections() -> Int {
        return self.sections.count
    }
    
    func numberOfRowsInSection(_ section: Int) -> Int {
        guard section < self.sections.count else { return 0 }
        return self.sections[section].rows.count
    }
    
    func sectionTitle(at section: Int) -> String {
        guard section < self.sections.count else { return "" }
        return self.sections[section].title
    }
    
    func rowModelAtIndexPath(_ indexPath: IndexPath) -> HMSettingsViewModelTableViewRowModel? {
        guard indexPath.section < self.sections.count,
              indexPath.row < self.sections[indexPath.section].rows.count else {
            return nil
        }
        return self.sections[indexPath.section].rows[indexPath.row]
    }
    
    func indexPathWithCellType(_ type: Int) -> IndexPath? {
        for (sectionIndex, section) in self.sections.enumerated() {
            if let rowIndex = section.rows.firstIndex(where: { $0.cellType == type }) {
                return IndexPath(row: rowIndex, section: sectionIndex)
            }
        }
        return nil
    }
}

// MARK: - Private
extension HMSettingsViewModel {
    
    private func buildViewModel() {
        self.sections.removeAll()
        
        // 裝置權限
        var devicePermissionCellTypes: [HMSettingsViewModelCellType] = []
        
        if !HMPermission.locationLibrary.notDetermined {
            // 定位
            devicePermissionCellTypes.append(.locationPermission)
        }
        
        if !HMPermission.cameraLibrary.notDetermined {
            // 相機
            devicePermissionCellTypes.append(.cameraPermission)
        }
        self.appendSection(.permissions, title: "裝置權限", cellTypes: devicePermissionCellTypes)
        
        // 系統資料
        self.appendSection(.systemData, title: "系統資料", cellTypes: [.appVersion, .apiSource, .hotelCount])
        
        // 輔助使用
        self.appendSection(.systemData, title: "輔助使用", cellTypes: [.downloadSettings, .mapSettings])
    }
    
    /// 新增設定頁面的 Section 與其對應的 Cell ViewModel 列表。
    /// - Parameters:
    ///   - sectionType: Section 的類型分類（例如：`notificationsAndReminders`）。
    ///   - title: Section 的標題名稱。
    ///   - cellTypes: 該 Section 內包含的 Cell 類型陣列。若陣列為空則直接 Ignore 不處理。
    private func appendSection(_ sectionType: HMSettingsViewModelSectionType,
                               title: String,
                               cellTypes: [HMSettingsViewModelCellType]) {
        guard !cellTypes.isEmpty else { return }
        let rows = cellTypes.map {
            self.createViewModel($0)
        }
        self.sections.append(HMSettingsViewModelTableViewSectionModel(sectionType: sectionType, title: title, rows: rows))
    }
    
    private func createViewModel(_ cellType: HMSettingsViewModelCellType) -> HMSettingsViewModelTableViewRowModel {
        let model: Any
        
        switch cellType {
        case .locationPermission:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "定位"
            cellModel.rightText = HMPermission.locationLibrary.locationAuthorizationString()
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .cameraPermission:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "相機"
            cellModel.rightText = HMPermission.cameraLibrary.cameraAuthorizationString()
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .appVersion:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "APP 版本"
            cellModel.rightText = String(format: "v%@(%@)", Bundle.main.shortVersion, Bundle.main.buildVersion)
            cellModel.cellStyle = .info
            model = cellModel
            
        case .apiSource:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "資料來源"
            cellModel.rightText = "政府資料開放平臺"
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .hotelCount:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "目前旅宿總筆數"
            cellModel.rightText = "\(HotelDataManager.shared.totalCount) 間"
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .downloadSettings:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "下載設定"
            cellModel.rightText = "離線旅宿資料"
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .mapSettings:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "地圖設定"
            cellModel.rightText = "範圍與標記"
            cellModel.cellStyle = .arrow
            model = cellModel
        }
        return HMSettingsViewModelTableViewRowModel(cellType: cellType.rawValue, cellModel: model)
    }
}

