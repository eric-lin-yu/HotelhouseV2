//
//  HMExploreFilterState.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import Foundation

/// 篩選只作用於已完成搜尋的範圍；同維度多選為或，不同維度為且。
struct HMExploreFilterState: Equatable {
    var types: Set<String> = []
    var priceBucket: HMExplorePriceBucket?
    var hideSaved = false
    var regions: Set<String> = []
    var facilities: Set<HMExploreFacility> = []

    var activeCount: Int {
        [!self.types.isEmpty, self.priceBucket != nil, self.hideSaved,
         !self.regions.isEmpty, !self.facilities.isEmpty].filter { $0 }.count
    }

    /// 排除指定維度，供 facet 筆數計算使用。
    func excluding(_ dimension: HMExploreFilterDimension) -> Self {
        var result = self
        switch dimension {
        case .types: result.types = []
        case .price: result.priceBucket = nil
        case .saved: result.hideSaved = false
        case .regions: result.regions = []
        case .facilities: result.facilities = []
        }
        return result
    }

    /// 使用本機收藏快照套用篩選；沒有有效價格的旅宿不符合價格條件。
    func results(in hotels: [Hotel], savedIDs: Set<String>) -> [Hotel] {
        hotels.filter { hotel in
            (self.types.isEmpty || self.types.contains(hotel.hotelClass.rawValue))
                && (self.regions.isEmpty || self.regions.contains(HMExploreSearchCriteria.normalized(hotel.addressInfo.city)))
                && (!self.hideSaved || !savedIDs.contains(hotel.id))
                && (self.priceBucket.map { bucket in
                    bucket.matches(hotel)
                } ?? true)
                && self.facilities.allSatisfy { $0.matches(hotel) }
        }
    }
}

enum HMExploreFilterDimension: CaseIterable {
    case types, price, saved, facilities, regions

    var title: String {
        switch self {
        case .types: return "旅宿類型（可複選）"
        case .price: return "每晚起價（僅供參考）"
        case .saved: return "收藏狀態"
        case .facilities: return "設施（須全部符合）"
        case .regions: return "地區（可複選）"
        }
    }
}

enum HMExplorePriceBucket: String, CaseIterable {
    case under1500, from1500To3000, from3000To5000, over5000

    var title: String {
        switch self {
        case .under1500: return "1,500 以下"
        case .from1500To3000: return "1,500–3,000"
        case .from3000To5000: return "3,000–5,000"
        case .over5000: return "5,000 以上"
        }
    }

    /// 每間旅宿以有效價格區間最低價歸入唯一區間。
    func matches(_ hotel: Hotel) -> Bool {
        guard let price = hotel.referencePriceRange?.lowerBound else { return false }
        return self.range.contains(price)
    }

    private var range: ClosedRange<Int> {
        switch self {
        case .under1500: return 1...1500
        case .from1500To3000: return 1501...3000
        case .from3000To5000: return 3001...5000
        case .over5000: return 5001...Int.max
        }
    }
}

/// 僅提供 API 具有明確數量欄位的設施，不推測自由文字中的服務。
enum HMExploreFacility: String, CaseIterable {
    case parking, accessibleRooms

    var title: String {
        switch self {
        case .parking: return "停車位"
        case .accessibleRooms: return "無障礙客房"
        }
    }

    /// 以結構化數量判斷設施，零或缺值視為未確認提供。
    func matches(_ hotel: Hotel) -> Bool {
        switch self {
        case .parking: return hotel.parkingSpace > 0
        case .accessibleRooms: return hotel.accessibilityRooms > 0
        }
    }
}
