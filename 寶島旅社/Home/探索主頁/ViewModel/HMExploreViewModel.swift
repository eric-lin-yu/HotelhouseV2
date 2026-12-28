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

    private var lastLoadedDate: Date?
    private var cachedSearchScope: [Hotel]?
    private var cachedHeader: HMExploreHeaderModel?
    private var savedIDs: Set<String> = []

    private var dataChangesTask: Task<Void, Never>?

    init(hotels: [Hotel] = [], realmManager: RealmManager? = .shard) {
        self.realmManager = realmManager
        self.allHotels = hotels
        self.lastLoadedDate = hotels.isEmpty ? nil : Date()
        self.savedIDs = Set(realmManager?.objects(RLM_CollectionsHotels.self).map(\.id) ?? [])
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
        self.lastLoadedDate = Date()
        self.cachedSearchScope = nil
        // 自己載入資料期間由完成處統一更新，避免通知與載入各重算一次。
        if !self.isLoading { self.applySearchCriteria() }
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
        self.cachedHeader = nil
        self.filteredHotels = self.searchCriteria?.results(inSearchScope: self.searchScope, savedIDs: self.savedIDs, location: self.currentLocation) ?? []
        self.delegate?.reloadData()
    }

    /// 載入旅宿資料並回報等待與失敗狀態，避免查詢期間誤顯示零結果。
    func fetchDataIfNeeded() {
        guard !self.isLoading else { return }
        // 同日返回沿用快照，跨日仍交由既有服務檢查線上或離線資料。
        if let date = self.lastLoadedDate, Calendar.current.isDateInToday(date) { return }
        self.isLoading = true
        self.loadErrorMessage = nil
        self.delegate?.reloadData()
        Task {
            defer {
                self.isLoading = false
                self.applySearchCriteria()
            }
            let manager = HotelDataManager.shared
            do {
                try await manager.loadData()
                self.allHotels = manager.allHotels
                self.lastLoadedDate = Date()
                self.cachedSearchScope = nil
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
    /// - Returns: 更換搜尋範圍時是否清除了已套用的篩選。
    @discardableResult
    func setSearchCriteria(_ criteria: HMExploreSearchCriteria) -> Bool {
        self.cachedSearchScope = nil
        var didClearFilters = false
        var submitted = criteria
        if let previous = self.searchCriteria {
            submitted.sort = previous.sort
            if previous.keywords != criteria.keywords || previous.nearby?.latitude != criteria.nearby?.latitude
                || previous.nearby?.longitude != criteria.nearby?.longitude
                || previous.nearby?.radius != criteria.nearby?.radius {
                didClearFilters = previous.filters.activeCount > 0
                submitted.filters = HMExploreFilterState()
            }
        }
        if submitted.sort == .nearest && !self.canSortNearest { submitted.sort = .recommended }
        self.searchCriteria = submitted
        self.applySearchCriteria()
        return didClearFilters
    }

    /// 相容現有搜尋入口；空白輸入清空結果，非空白輸入支援多詞搜尋。
    /// - Returns: 本次查詢是否有符合條件的旅宿。
    func search(keyword: String) -> Bool {
        let criteria = HMExploreSearchCriteria(keyword: keyword)
        guard !criteria.keywords.isEmpty else {
            self.searchCriteria = nil
            self.cachedSearchScope = nil
            self.applySearchCriteria()
            return false
        }
        self.setSearchCriteria(criteria)
        return !self.filteredHotels.isEmpty
    }
}


// MARK: - 表頭與篩選
extension HMExploreViewModel {
    private var searchScope: [Hotel] {
        if let cachedSearchScope = self.cachedSearchScope { return cachedSearchScope }
        let scope = self.searchCriteria?.searchScope(in: self.allHotels) ?? []
        self.cachedSearchScope = scope
        return scope
    }

    var filterOptions: HMExploreHeaderModel {
        if let cachedHeader = self.cachedHeader { return cachedHeader }
        let header = self.makeHeaderModel()
        self.cachedHeader = header
        return header
    }

    /// 只在資料、條件或定位狀態異動後重建表頭快照。
    private func makeHeaderModel() -> HMExploreHeaderModel {
        let criteria = self.searchCriteria ?? HMExploreSearchCriteria()
        let scope = self.searchScope
        let facets = HMExploreFilterViewModel(hotels: scope, savedIDs: self.savedIDs,
                                              filters: criteria.filters, allowsRegions: false)
        let filters = criteria.filters
        let count = filters.activeCount
        let typeTitle: String
        if filters.types.isEmpty {
            typeTitle = "類型"
        } else if filters.types.count == 1, let type = filters.types.first {
            typeTitle = (HotelClass(rawValue: type) ?? .unknown).description
        } else {
            typeTitle = "類型 \(filters.types.count)"
        }
        let priceSelection = filters.priceBucket.map {
            "已選 " + $0.title.replacingOccurrences(of: "–", with: " 到 ")
        } ?? "未選"
        let priceItems = (facets.contents.first { $0.dimension == .price }?.rows ?? []).compactMap {
            row -> HMExploreHeaderModel.MenuItem? in
            guard case .price(let bucket) = row.option else { return nil }
            return .init(title: row.title, subtitle: "\(row.count) 間", isSelected: row.isSelected,
                         isEnabled: row.isEnabled, keepsPresented: false, action: .price(bucket))
        }
        let typeItems = (facets.contents.first { $0.dimension == .types }?.rows ?? []).compactMap {
            row -> HMExploreHeaderModel.MenuItem? in
            guard case .type(let type) = row.option else { return nil }
            return .init(title: row.title, subtitle: "\(row.count) 間", isSelected: row.isSelected,
                         isEnabled: row.isEnabled, keepsPresented: true, action: .type(type))
        }
        var sorts: [HMExploreSearchCriteria.Sort] = [.recommended, .priceAscending, .priceDescending]
        if self.canSortNearest { sorts.append(.nearest) }
        let sortItems = sorts.map {
            HMExploreHeaderModel.MenuItem(title: $0.title, subtitle: nil, isSelected: criteria.sort == $0,
                                           isEnabled: true, keepsPresented: false, action: .sort($0))
        }
        return HMExploreHeaderModel(
            summaryTitle: "\(self.searchSummary)　\(self.numberOfRows) 間 ›",
            summaryAccessibilityLabel: "\(self.searchSummary)，\(self.numberOfRows) 間，重新搜尋",
            filter: .init(title: "篩選",
                          accessibilityLabel: count > 0 ? "篩選，已套用 \(count) 個維度" : "篩選",
                          symbolName: "line.3.horizontal.decrease", emphasis: count > 0 ? .outlined : .normal),
            price: .init(title: filters.priceBucket?.title ?? "價格",
                         accessibilityLabel: "價格，\(priceSelection)，選單", symbolName: "chevron.down",
                         emphasis: filters.priceBucket == nil ? .normal : .filled,
                         menuTitle: "每晚起價（僅供參考）", menuItems: priceItems),
            type: .init(title: typeTitle,
                        accessibilityLabel: "旅宿類型，\(filters.types.isEmpty ? "未選" : typeTitle)，多選選單",
                        symbolName: "chevron.down", emphasis: filters.types.isEmpty ? .normal : .filled,
                        menuTitle: "旅宿類型（可複選）", menuItems: typeItems),
            sort: .init(title: criteria.sort.shortTitle,
                        accessibilityLabel: "排序，\(criteria.sort.title)，選單", symbolName: "arrow.up.arrow.down",
                        emphasis: criteria.sort == .recommended ? .normal : .outlined, menuItems: sortItems),
            badgeText: count > 0 ? "\(count)" : nil,
            showsClearButton: count > 0,
            priceNotice: facets.missingPriceCount > 0 ? "已隱藏 \(facets.missingPriceCount) 間未提供價格" : nil)
    }

    /// 由目前搜尋範圍及收藏快照建立獨立草稿，不重抓旅宿資料。
    func makeFilterViewModel() -> HMExploreFilterViewModel {
        let criteria = self.searchCriteria ?? HMExploreSearchCriteria()
        let scope = self.searchScope
        return HMExploreFilterViewModel(hotels: scope, savedIDs: self.savedIDs,
                                        filters: criteria.filters, allowsRegions: criteria.allowsRegionFilter(in: scope))
    }

    /// 明確提交草稿後才改變結果。
    func setFilters(_ filters: HMExploreFilterState) {
        guard self.searchCriteria?.filters != filters else { return }
        self.searchCriteria?.filters = filters
        self.applySearchCriteria()
    }

    /// 快捷選單直接修改已套用狀態，與面板共用同一份篩選。
    func setQuickFilter(_ action: HMExploreFilterAction) {
        guard var filters = self.searchCriteria?.filters else { return }
        switch action {
        case .price(let bucket): filters.priceBucket = bucket
        case .type(let type):
            if !filters.types.insert(type).inserted { filters.types.remove(type) }
        case .clear: filters = HMExploreFilterState()
        default: return
        }
        self.setFilters(filters)
    }

    /// 排序不改變搜尋範圍與篩選；定位權限不足時回到推薦。
    func setSort(_ sort: HMExploreSearchCriteria.Sort) {
        self.searchCriteria?.sort = sort == .nearest && !self.canSortNearest ? .recommended : sort
        self.applySearchCriteria()
    }

    /// 同步定位權限與有效位置；撤銷授權後移除座標並取消距離排序。
    func setLocation(_ location: CLLocation?, authorized: Bool) {
        let newLocation = authorized ? location : nil
        let locationChanged = self.currentLocation?.coordinate.latitude != newLocation?.coordinate.latitude
            || self.currentLocation?.coordinate.longitude != newLocation?.coordinate.longitude
        let authorizationChanged = self.canSortNearest != authorized
        self.currentLocation = newLocation
        self.canSortNearest = authorized
        guard locationChanged || authorizationChanged else { return }
        if !authorized && self.searchCriteria?.sort == .nearest { self.searchCriteria?.sort = .recommended }
        // 價格及名稱排序不受座標影響；授權變化仍需更新選單。
        if authorizationChanged || self.searchCriteria?.sort == .recommended || self.searchCriteria?.sort == .nearest {
            self.applySearchCriteria()
        }
    }

    /// 提供卡片收藏狀態，避免 Cell 直接存取服務。
    func isHotelSaved(_ hotel: Hotel) -> Bool {
        self.savedIDs.contains(hotel.id)
    }

    /// 收藏頁或卡片異動後重新套用隱藏已收藏條件。
    func setSavedHotelsChanged() {
        let ids = Set(self.realmManager?.objects(RLM_CollectionsHotels.self).map(\.id) ?? [])
        guard ids != self.savedIDs else { return }
        self.savedIDs = ids
        if self.searchCriteria?.filters.hideSaved == true {
            self.applySearchCriteria()
        } else {
            self.cachedHeader = nil
            self.delegate?.reloadData()
        }
    }
}
