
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

    var filterCount: Int { self.criteria.filters.activeCount }
    var priceTitle: String {
        self.criteria.filters.priceBucket.map { "價格 \($0.title)" } ?? "價格"
    }
}

enum HMExploreFilterAction {
    case showFilters
    case showPrice
    case sort(HMExploreSearchCriteria.Sort)

    var isPrice: Bool {
        if case .showPrice = self { return true }
        return false
    }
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
