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
    /// 篩選的地區或縣市名稱；為 `nil` 時表示不限制地區
    var region: String?
    /// 篩選的旅宿等級或星級類別；為 `nil` 時表示不限制等級
    var hotelClass: HotelClass?
    /// 篩選的預算／價格區間（閉區間 `min...max`）；為 `nil` 時表示不限制價格
    var priceRange: ClosedRange<Int>?
    /// 附近搜尋條件（例如中心座標與搜尋半徑）；為 `nil` 時表示不啟用附近篩選
    var nearby: Nearby?
    /// 搜尋結果排序方式（預設為來源原始順序 `.sourceOrder`）
    var sort: Sort = .sourceOrder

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
        /// 依資料來源回傳的原始順序排序
        case sourceOrder
        /// 依價格由低到高排序（升冪）
        case priceAscending
        /// 依價格由高到低排序（降冪）
        case priceDescending
        /// 依旅宿名稱排序
        case name
    }

    var keywords: [String] {
        Self.normalized(self.keyword).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    var summary: String {
        var parts = self.keywords
        if let region = self.region, !region.isEmpty { parts.append(region) }
        if let hotelClass = self.hotelClass { parts.append(hotelClass.description) }
        if let nearby = self.nearby {
            parts.append("目前位置 \(nearby.radius.rawValue) 公尺內")
        }
        if let priceRange = self.priceRange {
            parts.append("NT$ \(priceRange.lowerBound)–\(priceRange.upperBound)")
        }
        return parts.isEmpty ? "全部旅宿" : parts.joined(separator: "・")
    }

    /// 正規化輸入與資料中的台／臺，保留原資料供顯示。
    static func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "台", with: "臺")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 套用各詞皆符合、各條件交集的搜尋規則；價格缺值永遠排在價格排序最後。
    /// - Parameter hotels: 上層已載入的旅宿資料。
    /// - Returns: 篩選及排序後的旅宿；相同排序值維持來源順序。
    func results(in hotels: [Hotel]) -> [Hotel] {
        let keywords = self.keywords
        let results = hotels.filter { hotel in
            let fields = [hotel.name, hotel.fullAddress, hotel.hotelClass.description].map(Self.normalized)
            guard keywords.allSatisfy({ word in fields.contains { $0.localizedStandardContains(word) } }) else {
                return false
            }
            if let region = self.region,
               Self.normalized(hotel.addressInfo.city) != Self.normalized(region) { return false }
            if let hotelClass = self.hotelClass, hotel.hotelClass != hotelClass { return false }
            if let priceRange = self.priceRange {
                guard let reference = hotel.referencePriceRange, reference.overlaps(priceRange) else { return false }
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
        return results.enumerated().sorted { lhs, rhs in
            switch self.sort {
            case .sourceOrder:
                return lhs.offset < rhs.offset
            case .name:
                let comparison = lhs.element.name.localizedStandardCompare(rhs.element.name)
                return comparison == .orderedSame ? lhs.offset < rhs.offset : comparison == .orderedAscending
            case .priceAscending, .priceDescending:
                let left = lhs.element.referencePriceRange?.lowerBound
                let right = rhs.element.referencePriceRange?.lowerBound
                switch (left, right) {
                case let (left?, right?) where left != right:
                    return self.sort == .priceAscending ? left < right : left > right
                case (nil, _?): return false
                case (_?, nil): return true
                default: return lhs.offset < rhs.offset
                }
            }
        }.map(\.element)
    }
}
