
//
//  HMExploreHeaderModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import Foundation

struct HMExploreHeaderModel {
    struct Button {
        enum Emphasis {
            case normal, outlined, filled
        }
        let title: String
        let accessibilityLabel: String
        let symbolName: String
        let emphasis: Emphasis
        var menuTitle: String = ""
        var menuItems: [MenuItem] = []
    }

    struct MenuItem {
        let title: String
        let subtitle: String?
        let isSelected: Bool
        let isEnabled: Bool
        let keepsPresented: Bool
        let action: HMExploreFilterAction
    }

    let summaryTitle: String
    let summaryAccessibilityLabel: String
    let filter: Button
    let price: Button
    let type: Button
    let sort: Button
    let badgeText: String?
    let showsClearButton: Bool
    let priceNotice: String?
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
        case .recommended:
            return "推薦"
        case .priceAscending:
            return "價格低到高"
        case .priceDescending:
            return "價格高到低"
        case .name:
            return "名稱排序"
        case .nearest:
            return "離我最近"
        }
    }
}

extension HMExploreSearchCriteria.Sort {
    var shortTitle: String {
        switch self {
        case .recommended:
            return "推薦"
        case .priceAscending:
            return "價格↑"
        case .priceDescending:
            return "價格↓"
        case .name:
            return "名稱"
        case .nearest:
            return "最近"
        }
    }
}
