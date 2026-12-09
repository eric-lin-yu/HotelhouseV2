import Foundation

enum HMCollectionFilter: Hashable {
    case all
    case region(String)
    case hasNote
    case unrated
    case tag(String)

    var title: String {
        switch self {
        case .all: return "全部"
        case .region(let region): return region
        case .hasNote: return "有筆記"
        case .unrated: return "未評分"
        case .tag(let tag): return "#\(tag)"
        }
    }

    /// 判斷單一膠囊是否符合收藏資料。
    func matches(_ item: HMCollectionItem) -> Bool {
        switch self {
        case .all: return true
        case .region(let region): return item.region == region
        case .hasNote: return item.hasNote
        case .unrated: return item.rating == nil
        case .tag(let tag): return item.tags.contains(tag)
        }
    }
}

struct HMCollectionFilterOption {
    let filter: HMCollectionFilter
    let count: Int
    let isSelected: Bool
}

enum HMCollectionSort: String, CaseIterable {
    case recent, name, rating

    var title: String {
        switch self {
        case .recent: return "最近收藏"
        case .name: return "名稱排序"
        case .rating: return "我的評分"
        }
    }
}
