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
}

@MainActor
final class AboutViewModel {
    private(set) var contents: [(section: AboutViewSectionType, rows: [AboutViewRowModel])] = []
    private let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    weak var delegate: AboutViewModelDelegate?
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

    /// 建立設定首頁的三個區塊。
    private func buildViewModel() {
        let manager = HotelDataManager.shared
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
                    AboutViewRowModel(type: .mapSettings, subtitle: "範圍與標記", isClickable: true)
                ])
            ]
    }

    /// 目前使用資料的日期與來源。
    var hotelDataDescription: String {
        let manager = HotelDataManager.shared
        let date = manager.lastUpdateDate.formatDateToYearMonthDay() ?? "尚無資料"
        return "更新日期：\(date)\n使用來源：\(manager.dataSource.rawValue)"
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

