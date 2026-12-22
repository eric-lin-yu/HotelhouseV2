
//
//  HMExploreHeaderModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import Foundation

/// 表頭只顯示已套用的篩選與排序。
struct HMExploreHeaderModel {
    let summary: String
    let resultCount: Int
    let criteria: HMExploreSearchCriteria
    let canSortNearest: Bool
    let missingPriceCount: Int
    let priceOptions: [HMExploreFilterViewModelTableViewRowModel]
    let typeOptions: [HMExploreFilterViewModelTableViewRowModel]

    var filterCount: Int { self.criteria.filters.activeCount }
    var priceTitle: String {
        self.criteria.filters.priceBucket?.title ?? "價格"
    }
    var typeTitle: String {
        let types = self.criteria.filters.types
        guard !types.isEmpty else { return "類型" }
        if types.count == 1, let value = types.first {
            return (HotelClass(rawValue: value) ?? .unknown).description
        }
        return "類型 \(types.count)"
    }
}

enum HMExploreFilterAction {
    case showFilters
    case price(HMExplorePriceBucket?)
    case type(String)
    case clear
    case sort(HMExploreSearchCriteria.Sort)

}

extension HMExploreSearchCriteria.Sort {
    var title: String {
        switch self {
        case .recommended: return "推薦"
        case .priceAscending: return "價格低到高"
        case .priceDescending: return "價格高到低"
        case .name: return "名稱排序"
        case .nearest: return "離我最近"
        }
    }
}

extension HMExploreSearchCriteria.Sort {
    var shortTitle: String {
        switch self {
        case .recommended: return "推薦"
        case .priceAscending: return "價格↑"
        case .priceDescending: return "價格↓"
        case .name: return "名稱"
        case .nearest: return "最近"
        }
    }
}
