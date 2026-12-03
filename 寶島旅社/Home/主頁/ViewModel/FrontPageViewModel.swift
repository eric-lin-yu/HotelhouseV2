//
//  FrontPageViewModel.swift
//  寶島旅社
//
//  Created by wistronits on 2025/12/18.
//  Copyright © 2025 Eric Lin. All rights reserved.
//

import Foundation

@MainActor
protocol FrontPageViewModelDelegate: AnyObject {
    func reloadData()
    func viewModelDidFail(_ error: Error)
    func presentUpdateSuggestion(serverTime: String)
}

@MainActor
class FrontPageViewModel {
    
    private var dataChangesTask: Task<Void, Never>?

    init() {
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
        self.filteredHotels = self.currentKeyword.isEmpty ? [] :
            self.allHotels.filter { $0.matches(keyword: self.currentKeyword) }
        self.delegate?.reloadData()
    }

    weak var delegate: FrontPageViewModelDelegate?
    
    private(set) var allHotels: [Hotel] = []
    private(set) var filteredHotels: [Hotel] = []
    
    var numberOfRows: Int {
        filteredHotels.count
    }
    
    func hotel(at index: Int) -> Hotel {
        filteredHotels[index]
    }
    
    private var isLoading = false
    private var currentKeyword = ""

    func fetchDataIfNeeded() {
        guard !isLoading else { return }
        isLoading = true
        Task {
            defer { isLoading = false }
            let manager = HotelDataManager.shared
            do {
                try await manager.loadData()
                allHotels = manager.allHotels
                filteredHotels = currentKeyword.isEmpty ? [] : allHotels.filter { $0.matches(keyword: currentKeyword) }
                delegate?.reloadData()
                if manager.usesOfflineData && !manager.isUpdatedToday {
                    manager.checkVersion { result in
                        if case .needUpdate(let serverTime) = result {
                            self.delegate?.presentUpdateSuggestion(serverTime: serverTime)
                        }
                    }
                }
            } catch {
                delegate?.viewModelDidFail(error)
            }
        }
    }

    /// 執行搜尋並回傳是否有結果
    func search(keyword: String) -> Bool {
        let normalizedKeyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "台", with: "臺")
        
        currentKeyword = normalizedKeyword
        if normalizedKeyword.isEmpty {
            self.filteredHotels = []
            return false
        }
        
        // 執行過濾
        let results = allHotels.filter { $0.matches(keyword: normalizedKeyword) }
        
        if results.isEmpty {
            return false
        } else {
            self.filteredHotels = results
            self.delegate?.reloadData()
            return true
        }
    }
    
}
