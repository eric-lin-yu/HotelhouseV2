//
//  HMExploreSearchCriteria.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/14.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import Foundation
import CoreLocation

/// 探索頁已提交的查詢條件
struct HMExploreSearchCriteria {
    /// 搜尋關鍵字（例如旅宿名稱、地址或關鍵詞；空字串表示不限制關鍵字）
    var keyword: String = ""
    var filters = HMExploreFilterState()
    /// 附近搜尋條件（例如中心座標與搜尋半徑）；為 `nil` 時表示不啟用附近篩選
    var nearby: Nearby?
    /// 搜尋結果排序方式（預設為相關性推薦 `.recommended`）
    var sort: Sort = .recommended

    /// 附近搜尋的中心座標與搜尋半徑設定
    struct Nearby {
        /// 搜尋中心點的緯度（WGS84 座標）
        let latitude: Double
        /// 搜尋中心點的經度（WGS84 座標）
        let longitude: Double
        /// 搜尋半徑範圍設定
        let radius: HMMapRadius
    }

    /// 搜尋結果的排序規則
    enum Sort {
        /// 依名稱相關性、距離與名稱排序
        case recommended
        /// 依價格由低到高排序（升冪）
        case priceAscending
        /// 依價格由高到低排序（降冪）
        case priceDescending
        /// 依旅宿名稱排序
        case name
        case nearest
    }

    var keywords: [String] {
        Self.normalized(self.keyword).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    var summary: String {
        var parts = self.keywords
        if let nearby = self.nearby {
            parts.append("目前位置 \(nearby.radius.rawValue) 公尺內")
        }
        return parts.isEmpty ? "全部旅宿" : parts.joined(separator: "・")
    }

    /// 正規化輸入與資料中的台／臺，保留原資料供顯示。
    static func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "台", with: "臺")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 只套用搜尋詞與附近搜尋範圍，不套用面板篩選。
    /// - Parameter hotels: 上層已載入的旅宿資料。
    /// - Returns: 搜尋範圍內的旅宿，保留來源順序供 facet 計算。
    func searchScope(in hotels: [Hotel]) -> [Hotel] {
        let keywords = self.keywords
        let results = hotels.filter { hotel in
            let fields = [hotel.name, hotel.fullAddress, hotel.hotelClass.description].map(Self.normalized)
            guard keywords.allSatisfy({ word in fields.contains { $0.localizedStandardContains(word) } }) else {
                return false
            }
            if let nearby = self.nearby {
                let coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
                let center = CLLocationCoordinate2D(latitude: nearby.latitude, longitude: nearby.longitude)
                guard CLLocationCoordinate2DIsValid(coordinate), CLLocationCoordinate2DIsValid(center),
                      !(hotel.py == 0 && hotel.px == 0) else { return false }
                let distance = CLLocation(latitude: hotel.py, longitude: hotel.px).distance(
                    from: CLLocation(latitude: nearby.latitude, longitude: nearby.longitude))
                guard distance <= Double(nearby.radius.rawValue) else { return false }
            }
            return true
        }
        return results
    }

    /// 套用篩選後排序；缺價格或座標排最後，同分依名稱及 ID 保持穩定。
    func results(in hotels: [Hotel], savedIDs: Set<String> = [], location: CLLocation? = nil) -> [Hotel] {
        self.results(inSearchScope: self.searchScope(in: hotels), savedIDs: savedIDs, location: location)
    }

    /// 使用已建立的搜尋範圍，避免調整篩選或排序時再次掃描全資料。
    func results(inSearchScope scope: [Hotel], savedIDs: Set<String>, location: CLLocation?) -> [Hotel] {
        let results = self.filters.results(in: scope, savedIDs: savedIDs)
        let keywords = self.keywords
        let query = Self.normalized(self.keyword).lowercased()
        func rank(_ hotel: Hotel) -> Int {
            guard !query.isEmpty else { return 0 }
            let name = Self.normalized(hotel.name).lowercased()
            if name == query || name.hasPrefix(query) { return 0 }
            if keywords.allSatisfy({ name.localizedStandardContains($0) }) { return 1 }
            if keywords.allSatisfy({ Self.normalized(hotel.fullAddress).localizedStandardContains($0) }) { return 2 }
            return 3
        }
        func distance(_ hotel: Hotel) -> Double {
            guard let location, CLLocationCoordinate2DIsValid(.init(latitude: hotel.py, longitude: hotel.px)),
                  hotel.py != 0 || hotel.px != 0 else { return .infinity }
            return CLLocation(latitude: hotel.py, longitude: hotel.px).distance(from: location)
        }
        // 昂貴的比對與距離只計算一次，不放進 O(n log n) 的排序比較器。
        let ranked = results.map { hotel in
            (hotel: hotel,
             rank: self.sort == .recommended ? rank(hotel) : 0,
             distance: self.sort == .recommended || self.sort == .nearest ? distance(hotel) : .infinity,
             price: hotel.referencePriceRange?.lowerBound)
        }
        return ranked.sorted { left, right in
            switch self.sort {
            case .recommended:
                if left.rank != right.rank { return left.rank < right.rank }
                if left.distance != right.distance { return left.distance < right.distance }
            case .nearest:
                if left.distance != right.distance { return left.distance < right.distance }
            case .priceAscending, .priceDescending:
                let lhs = left.price
                let rhs = right.price
                switch (lhs, rhs) {
                case let (lhs?, rhs?) where lhs != rhs:
                    return self.sort == .priceAscending ? lhs < rhs : lhs > rhs
                case (nil, _?): return false
                case (_?, nil): return true
                default: break
                }
            case .name: break
            }
            let comparison = left.hotel.name.localizedStandardCompare(right.hotel.name)
            return comparison == .orderedSame ? left.hotel.id < right.hotel.id : comparison == .orderedAscending
        }.map(\.hotel)
    }

    /// 地區僅供無地名限制、名稱命中且跨地區的查詢使用。
    func allowsRegionFilter(in scope: [Hotel]) -> Bool {
        let keywords = self.keywords
        guard self.nearby == nil, !self.keywords.isEmpty,
              Set(scope.map { Self.normalized($0.addressInfo.city) }.filter { !$0.isEmpty }).count > 1 else { return false }
        let places = Set(scope.flatMap { [Self.normalized($0.addressInfo.city), Self.normalized($0.addressInfo.town)] }
            .filter { !$0.isEmpty })
        let hasPlaceKeyword = self.keywords.contains { word in
            places.contains { place in
                place.localizedStandardContains(word) || word.localizedStandardContains(place)
            }
        }
        return !hasPlaceKeyword && scope.contains { hotel in
            keywords.allSatisfy { Self.normalized(hotel.name).localizedStandardContains($0) }
        }
    }
}
