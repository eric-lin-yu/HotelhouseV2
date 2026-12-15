//
//  HMExploreViewModel.swift
//  寶島旅社
//
//  Created by wistronits on 2025/12/18.
//  Copyright © 2025 Eric Lin. All rights reserved.
//

import Foundation

@MainActor
protocol HMExploreViewModelDelegate: AnyObject {
    func reloadData()
    func viewModelDidFail(_ error: Error)
    func presentUpdateSuggestion(serverTime: String)
}

@MainActor
class HMExploreViewModel {
    
    private var dataChangesTask: Task<Void, Never>?

    init(hotels: [Hotel] = []) {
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
        self.filteredHotels = self.searchCriteria?.results(in: self.allHotels) ?? []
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
        self.searchCriteria = criteria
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
