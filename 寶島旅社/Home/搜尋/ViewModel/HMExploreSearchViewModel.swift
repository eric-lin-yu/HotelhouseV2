//
//  HMExploreSearchViewModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/14.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import Foundation
import CoreLocation

// MARK: - HMExploreSearchViewModelDelegate
protocol HMExploreSearchViewModelDelegate: AnyObject {
    func searchEntryDidUpdate()
    func searchEntryDidSubmit(_ criteria: HMExploreSearchCriteria)
    func searchEntryDidFail(_ message: String)
}

@MainActor
final class HMExploreSearchViewModel: NSObject {
    weak var delegate: HMExploreSearchViewModelDelegate?
    private let defaults: UserDefaults
    private let locationManager: CLLocationManager
    private let radius: HMMapRadius
    private let originalCriteria: HMExploreSearchCriteria?
    private var locationTimeout: Task<Void, Never>?
    private var requestID: UUID?
    private static let historyKey = "hm_explore_recent_searches"
    private(set) var keyword: String
    private(set) var isLocating = false
    let popularRegions = HMExplorePopularRegion.allCases

    var recentSearches: [String] {
        Array((self.defaults.stringArray(forKey: Self.historyKey) ?? []).prefix(5))
    }

    init(criteria: HMExploreSearchCriteria?, defaults: UserDefaults,
         locationManager: CLLocationManager, radius: HMMapRadius) {
        self.originalCriteria = criteria
        self.keyword = criteria?.keyword ?? ""
        self.defaults = defaults
        self.locationManager = locationManager
        self.radius = radius
        super.init()
        self.locationManager.delegate = self
        self.locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    deinit { self.locationTimeout?.cancel() }

    /// 同步文字草稿，取消尚未完成的定位，避免延遲回覆蓋過輸入。
    func setKeyword(_ keyword: String) {
        self.cancelLocation()
        self.keyword = keyword
    }

    /// 提交文字搜尋；更換搜尋範圍時重設篩選，排序交由結果頁保留。
    func submitSearch() {
        self.cancelLocation()
        let keyword = self.keyword.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !keyword.isEmpty else {
            self.delegate?.searchEntryDidFail("請輸入地點或旅宿名稱")
            return
        }
        var criteria = self.originalCriteria ?? HMExploreSearchCriteria()
        if keyword != self.originalCriteria?.keyword || criteria.nearby != nil { criteria.filters = HMExploreFilterState() }
        criteria.keyword = keyword
        criteria.nearby = nil
        self.saveRecentSearch(keyword)
        self.delegate?.searchEntryDidSubmit(criteria)
    }

    /// 點擊最近搜尋或熱門地區後直接查詢。
    func submitSuggestion(_ keyword: String) {
        self.setKeyword(keyword)
        self.submitSearch()
    }

    /// 經共用權限入口取得授權後，要求一次定位；超時或拒絕均可重新操作。
    func requestLocation() {
        guard !self.isLocating else { return }
        let id = UUID()
        self.requestID = id
        self.isLocating = true
        self.delegate?.searchEntryDidUpdate()
        HMPermissionHelper.automaticallyPermissionAuthorized(kind: .location) { [weak self] authorized in
            guard let self, self.requestID == id else { return }
            guard authorized else {
                self.finishLocationFailure("未取得定位權限，仍可輸入地點搜尋")
                return
            }
            self.locationManager.requestLocation()
            self.locationTimeout = Task { [weak self] in
                do { try await Task.sleep(nanoseconds: 15_000_000_000) }
                catch { return }
                guard let self, self.requestID == id else { return }
                self.finishLocationFailure("定位逾時，請重試或輸入地點搜尋")
            }
        }
    }

    /// 關閉入口或改用文字搜尋時取消定位，忽略後續回覆。
    func cancelLocation() {
        self.requestID = nil
        self.locationTimeout?.cancel()
        self.locationTimeout = nil
        self.locationManager.stopUpdatingLocation()
        let wasLocating = self.isLocating
        self.isLocating = false
        if wasLocating { self.delegate?.searchEntryDidUpdate() }
    }

    /// 儲存已提交文字，台／臺視為同筆，最近使用置前，最多五筆。
    private func saveRecentSearch(_ keyword: String) {
        var entries = self.recentSearches.filter {
            HMExploreSearchCriteria.normalized($0).localizedCaseInsensitiveCompare(
                HMExploreSearchCriteria.normalized(keyword)) != .orderedSame
        }
        entries.insert(keyword, at: 0)
        self.defaults.set(Array(entries.prefix(5)), forKey: Self.historyKey)
    }

    /// 結束定位並回報可恢復的錯誤。
    private func finishLocationFailure(_ message: String) {
        self.cancelLocation()
        self.delegate?.searchEntryDidFail(message)
    }
}

// MARK: - 定位結果
extension HMExploreSearchViewModel: CLLocationManagerDelegate {
    /// 以有效且近期的位置建立周邊查詢，不保存使用者座標到搜尋紀錄。
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard self.isLocating,
              let location = locations.last,
              location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 60,
              CLLocationCoordinate2DIsValid(location.coordinate) else { return }
        self.cancelLocation()
        var criteria = self.originalCriteria ?? HMExploreSearchCriteria()
        criteria.keyword = ""
        criteria.filters = HMExploreFilterState()
        criteria.nearby = .init(latitude: location.coordinate.latitude,
                                longitude: location.coordinate.longitude, radius: self.radius)
        self.delegate?.searchEntryDidSubmit(criteria)
    }

    /// 定位失敗後恢復入口按鈕。
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard self.isLocating else { return }
        self.finishLocationFailure("無法取得目前位置，請重試或輸入地點搜尋")
    }
}
