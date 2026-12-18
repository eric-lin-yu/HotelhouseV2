//
//  HMExploreViewModel.swift
//  寶島旅社
//
//  Created by wistronits on 2025/12/18.
//  Copyright © 2025 Eric Lin. All rights reserved.
//

import Foundation
import CoreLocation

@MainActor
protocol HMExploreViewModelDelegate: AnyObject {
    func reloadData()
    func viewModelDidFail(_ error: Error)
    func presentUpdateSuggestion(serverTime: String)
}

@MainActor
class HMExploreViewModel {
    
    private let realmManager: RealmManager?
    private(set) var currentLocation: CLLocation?
    private(set) var canSortNearest = false

    private var dataChangesTask: Task<Void, Never>?

    init(hotels: [Hotel] = [], realmManager: RealmManager? = .shard) {
        self.realmManager = realmManager
        self.allHotels = hotels
        self.dataChangesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmHotelDataDidChange) {
                guard !Task.isCancelled else { return }
                self?.setHotelDataChanged()
            }
        }
    }

    deinit { self.dataChangesTask?.cancel() }

    /// 使用新的實際資料重新套用目前搜尋條件，不發出網路請求。
    private func setHotelDataChanged() {
        self.allHotels = HotelDataManager.shared.allHotels
        self.applySearchCriteria()
    }

    weak var delegate: HMExploreViewModelDelegate?
    
    private(set) var allHotels: [Hotel] = []
    private(set) var filteredHotels: [Hotel] = []
    
    var numberOfRows: Int {
        filteredHotels.count
    }
    
    func hotel(at index: Int) -> Hotel {
        filteredHotels[index]
    }
    
    private(set) var isLoading = false
    private(set) var loadErrorMessage: String?
    private(set) var searchCriteria: HMExploreSearchCriteria?

    var hasSearched: Bool { self.searchCriteria != nil }
    var searchSummary: String { self.searchCriteria?.summary ?? "" }

    /// 以目前資料重新計算結果；未查詢時保持空列表。
    private func applySearchCriteria() {
        self.filteredHotels = self.searchCriteria?.results(in: self.allHotels, savedIDs: self.savedIDs, location: self.currentLocation) ?? []
        self.delegate?.reloadData()
    }

    /// 載入旅宿資料並回報等待與失敗狀態，避免查詢期間誤顯示零結果。
    func fetchDataIfNeeded() {
        guard !isLoading else { return }
        self.isLoading = true
        self.loadErrorMessage = nil
        self.delegate?.reloadData()
        Task {
            defer {
                self.isLoading = false
                self.delegate?.reloadData()
            }
            let manager = HotelDataManager.shared
            do {
                try await manager.loadData()
                allHotels = manager.allHotels
                self.applySearchCriteria()
                if manager.usesOfflineData && !manager.isUpdatedToday {
                    manager.checkVersion { result in
                        if case .needUpdate(let serverTime) = result {
                            self.delegate?.presentUpdateSuggestion(serverTime: serverTime)
                        }
                    }
                }
            } catch {
                self.loadErrorMessage = "資料讀取失敗，請重新搜尋或稍後再試"
                self.delegate?.viewModelDidFail(error)
            }
        }
    }

    /// 提交完整查詢條件，零結果也更新資料並通知畫面。
    func setSearchCriteria(_ criteria: HMExploreSearchCriteria) {
        var submitted = criteria
        if let previous = self.searchCriteria {
            submitted.sort = previous.sort
            if previous.keywords != criteria.keywords || previous.nearby?.latitude != criteria.nearby?.latitude
                || previous.nearby?.longitude != criteria.nearby?.longitude
                || previous.nearby?.radius != criteria.nearby?.radius {
                submitted.filters = HMExploreFilterState()
            }
        }
        if submitted.sort == .nearest && !self.canSortNearest { submitted.sort = .recommended }
        self.searchCriteria = submitted
        self.applySearchCriteria()
    }

    /// 相容現有搜尋入口；空白輸入清空結果，非空白輸入支援多詞搜尋。
    /// - Returns: 本次查詢是否有符合條件的旅宿。
    func search(keyword: String) -> Bool {
        let criteria = HMExploreSearchCriteria(keyword: keyword)
        guard !criteria.keywords.isEmpty else {
            self.searchCriteria = nil
            self.applySearchCriteria()
            return false
        }
        self.setSearchCriteria(criteria)
        return !self.filteredHotels.isEmpty
    }
}


// MARK: - 表頭與篩選
extension HMExploreViewModel {
    private var savedIDs: Set<String> {
        Set(self.realmManager?.objects(RLM_CollectionsHotels.self).map(\.id) ?? [])
    }

    var filterOptions: HMExploreHeaderModel {
        let criteria = self.searchCriteria ?? HMExploreSearchCriteria()
        let scope = criteria.searchScope(in: self.allHotels)
        let withoutPrice = criteria.filters.excluding(.price).results(in: scope, savedIDs: self.savedIDs)
        return HMExploreHeaderModel(summary: self.searchSummary, resultCount: self.numberOfRows,
                                    criteria: criteria, canSortNearest: self.canSortNearest,
                                    missingPriceCount: criteria.filters.priceBucket == nil ? 0
                                        : withoutPrice.filter { $0.referencePriceRange == nil }.count)
    }

    /// 由目前搜尋範圍及收藏快照建立獨立草稿，不重抓旅宿資料。
    func makeFilterViewModel() -> HMExploreFilterViewModel {
        let criteria = self.searchCriteria ?? HMExploreSearchCriteria()
        let scope = criteria.searchScope(in: self.allHotels)
        return HMExploreFilterViewModel(hotels: scope, savedIDs: self.savedIDs,
                                        filters: criteria.filters, allowsRegions: criteria.allowsRegionFilter(in: scope))
    }

    /// 明確提交草稿後才改變結果。
    func setFilters(_ filters: HMExploreFilterState) {
        self.searchCriteria?.filters = filters
        self.applySearchCriteria()
    }

    /// 排序不改變搜尋範圍與篩選；定位權限不足時回到推薦。
    func setSort(_ sort: HMExploreSearchCriteria.Sort) {
        self.searchCriteria?.sort = sort == .nearest && !self.canSortNearest ? .recommended : sort
        self.applySearchCriteria()
    }

    /// 同步定位權限與有效位置；撤銷授權後移除座標並取消距離排序。
    func setLocation(_ location: CLLocation?, authorized: Bool) {
        self.canSortNearest = authorized
        self.currentLocation = authorized ? location : nil
        if !authorized && self.searchCriteria?.sort == .nearest { self.searchCriteria?.sort = .recommended }
        self.applySearchCriteria()
    }

    /// 收藏頁或卡片異動後重新套用隱藏已收藏條件。
    func setSavedHotelsChanged() {
        self.applySearchCriteria()
    }
}
