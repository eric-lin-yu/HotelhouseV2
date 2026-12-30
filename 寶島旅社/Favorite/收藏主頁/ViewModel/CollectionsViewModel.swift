import Foundation
import RealmSwift

enum HMCollectionsViewModelCellType: Int {
    case collection
}

struct HMCollectionsViewModelTableViewRowModel {
    var cellType: Int = HMCollectionsViewModelCellType.collection.rawValue
    var cellModel: HMCommonCellModel?
}

@MainActor
protocol CollectionsViewModelDelegate: AnyObject {
    func reloadData()
    func viewModelDidFail()
}

/// 搜尋、膠囊、排序與分組均從同一份收藏快照衍生。
@MainActor
final class CollectionsViewModel {
    weak var delegate: CollectionsViewModelDelegate?
    private let realmManager: RealmManager?
    
    private(set) var items: [HMCollectionItem] = []
    private(set) var visibleItems: [HMCollectionItem] = []
    private(set) var filterOptions: [HMCollectionFilterOption] = []
    private(set) var selectedFilters = Set<HMCollectionFilter>()
    private(set) var sort: HMCollectionSort = .recent
    
    private var noteToken: NotificationToken?

    private var contents: [[HMCollectionsViewModelTableViewRowModel]] = []
    private var keyword = ""

    var allHotels: [Hotel] { self.items.map(\.hotel) }
    var visibleHotels: [Hotel] { self.visibleItems.map(\.hotel) }
    var summary: String {
        let total = self.items.count
        let notes = self.items.filter(\.hasNote).count
        let prefix = self.selectedFilters.isEmpty && self.keyword.isEmpty ? "" : "顯示 \(self.visibleItems.count) / "
        return "\(prefix)共 \(total) 間・\(notes) 間有筆記"
    }
    var emptyMessage: String {
        self.items.isEmpty ? "還沒有收藏旅宿\n到首頁或地圖，收藏想住的地方吧。" : "沒有符合條件的收藏\n試試其他關鍵字，或點選「全部」清除篩選。"
    }

    init(realmManager: RealmManager?) {
        self.realmManager = realmManager
        self.noteToken = realmManager?.sharedRealmObjecgt.objects(HMHotelNoteObject.self).observe { [weak self] change in
            if case .update = change { self?.loadHotels() }
        }
    }

    /// 重新讀取資料但保留搜尋與篩選；不再存在的標籤／地區會自動移除。
    func loadHotels() {
        guard let manager = self.realmManager else {
            self.delegate?.viewModelDidFail()
            return
        }
        let realm = manager.sharedRealmObjecgt
        let notes = Dictionary(uniqueKeysWithValues: realm.objects(HMHotelNoteObject.self).map {
            ($0.hotelID, $0.snapshot())
        })
        self.items = manager.getHotelsFromRealm().map { hotel in
            let collectedAt = realm.object(ofType: RLM_CollectionsHotels.self, forPrimaryKey: hotel.id)?.collectedAt
            return HMCollectionItem(hotel: hotel, note: notes[hotel.id], collectedAt: collectedAt)
        }
        let available = Set(self.availableFilters())
        self.selectedFilters.formIntersection(available)
        self.updateState()
    }

    /// 搜尋旅宿及筆記內容，回傳套用全部條件後的數量。
    @discardableResult
    func search(keyword: String) -> Int {
        self.keyword = HMCollectionItem.normalized(keyword)
        self.updateState()
        return self.visibleItems.count
    }

    /// 地區單選，智慧條件及標籤交集疊加；全部清除膠囊但保留搜尋字。
    func setFilter(_ filter: HMCollectionFilter) {
        switch filter {
        case .all:
            self.selectedFilters.removeAll()
        case .region:
            let wasSelected = self.selectedFilters.contains(filter)
            self.selectedFilters = self.selectedFilters.filter {
                if case .region = $0 { return false }
                return true
            }
            if !wasSelected { self.selectedFilters.insert(filter) }
        default:
            if !self.selectedFilters.insert(filter).inserted { self.selectedFilters.remove(filter) }
        }
        self.updateState()
    }

    /// 更新排序，舊收藏未知日期排在有日期資料之後，以名稱及 ID 穩定排序。
    func setSort(_ sort: HMCollectionSort) {
        self.sort = sort
        self.updateState()
    }

}

// MARK: - TableView ViewModel Getter
extension CollectionsViewModel {

    func numberOfTableSections() -> Int {
        return self.contents.count
    }
    
    func numberOfTableRows(in section: Int) -> Int {
        guard self.contents.indices.contains(section) else { return 0 }
        return self.contents[section].count
    }

    func rowModelAtIndexPath(_ indexPath: IndexPath) -> HMCollectionsViewModelTableViewRowModel? {
        guard self.contents.indices.contains(indexPath.section),
              self.contents[indexPath.section].indices.contains(indexPath.row) else { return nil }
        return self.contents[indexPath.section][indexPath.row]
    }
}

// MARK: - CellModel
extension CollectionsViewModel {

    /// 使用單一區段承載篩選表頭與平面清單；搜尋零結果仍保留表頭。
    private func buildViewModel() {
        guard !self.items.isEmpty else {
            self.contents = []
            return
        }
        self.contents = [self.visibleItems.map { self.createViewModel(.collection, item: $0) }]
    }

    /// 將收藏快照轉為卡片文案與封面來源。
    private func createViewModel(_ cellType: HMCollectionsViewModelCellType,
                                 item: HMCollectionItem) -> HMCollectionsViewModelTableViewRowModel {
        let model: HMCommonCellModel
        switch cellType {
        case .collection:
            let cellModel = CollectionsTableViewCellModel()
            cellModel.hotel = item.hotel
            cellModel.titleText = item.displayName
            cellModel.subTitleText = "\(item.region)  ·  \(item.typeTitle)"
            
            if let rating = item.rating {
                let value = max(0, min(5, rating))
                cellModel.ratingText = "我的評分  " + String(repeating: "★", count: value)
                    + String(repeating: "☆", count: 5 - value)
                cellModel.ratingAccessibilityLabel = "我的評分，\(value) 顆星，滿分 5 顆星"
            } else {
                cellModel.ratingText = "我的評分  尚未評分"
                cellModel.ratingAccessibilityLabel = "我的評分，尚未評分"
            }
            
            cellModel.previewText = item.note?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            cellModel.tagsText = item.tags.map { "#\($0)" }.joined(separator: "  ")
            cellModel.hasNote = item.hasNote
            cellModel.noteTitle = item.hasNote ? "編輯筆記" : "＋ 新增筆記"
            
            let photoCount = item.note?.photoFileNames.count ?? 0
            cellModel.noteSubtitle = photoCount > 0 ? "\(photoCount) 張照片 · 查看心得 ›" : "評分・照片・心得"
            cellModel.noteAccessibilityLabel = "\(cellModel.noteTitle)，\(item.displayName)"
            cellModel.menuAccessibilityLabel = "\(item.displayName)，收藏選單"
            
            if let fileName = item.note?.photoFileNames.first,
               !fileName.isEmpty, fileName != ".", fileName != "..",
               !fileName.contains("/"), !fileName.contains("\\") {
                cellModel.localCoverURL = URL.applicationSupportDirectory
                    .appendingPathComponent("HotelNotePhotos", isDirectory: true).appendingPathComponent(fileName)
            }
            cellModel.remoteCoverURL = item.hotel.images.first(where: { !$0.url.isEmpty })?.url
            model = cellModel
        }
        return HMCollectionsViewModelTableViewRowModel(cellType: cellType.rawValue, cellModel: model)
    }
}

// MARK: - 篩選及排序
extension CollectionsViewModel {
    /// 列出實際存在的地區與標籤，智慧條件固定保留，方便取消零結果篩選。
    private func availableFilters() -> [HMCollectionFilter] {
        let regions = Set(self.items.map(\.region)).sorted(by: Self.regionPrecedes)
        let tags = Set(self.items.flatMap(\.tags)).sorted()
        return [.all] + regions.map { .region($0) } + [.hasNote, .unrated] + tags.map { .tag($0) }
    }

    /// 膠囊數量以搜尋結果為基底，不受其他膠囊影響，避免選取後其他地區消失。
    private func updateState() {
        let searched = self.items.filter { $0.matches(keyword: self.keyword) }
        self.filterOptions = self.availableFilters().map { filter in
            HMCollectionFilterOption(filter: filter, count: searched.filter { filter.matches($0) }.count,
                                     isSelected: filter == .all ? self.selectedFilters.isEmpty : self.selectedFilters.contains(filter))
        }
        self.visibleItems = searched.filter { item in
            self.selectedFilters.allSatisfy { $0.matches(item) }
        }.sorted { lhs, rhs in
            switch self.sort {
            case .recent:
                if lhs.collectedAt != rhs.collectedAt {
                    return (lhs.collectedAt ?? .distantPast) > (rhs.collectedAt ?? .distantPast)
                }
            case .rating:
                if lhs.rating != rhs.rating { return (lhs.rating ?? 0) > (rhs.rating ?? 0) }
            case .name: break
            }
            let comparison = lhs.displayName.localizedStandardCompare(rhs.displayName)
            return comparison == .orderedSame ? lhs.hotel.id < rhs.hotel.id : comparison == .orderedAscending
        }
        self.buildViewModel()
        self.delegate?.reloadData()
    }

    /// 由北到南的地區順序，未知地區排最後。
    private static func regionPrecedes(_ lhs: String, _ rhs: String) -> Bool {
        let order = ["基隆市", "臺北市", "新北市", "桃園市", "新竹縣", "新竹市", "苗栗縣", "臺中市",
                     "彰化縣", "南投縣", "雲林縣", "嘉義縣", "嘉義市", "臺南市", "高雄市", "屏東縣",
                     "宜蘭縣", "花蓮縣", "臺東縣", "澎湖縣", "金門縣", "連江縣"]
        let a = order.firstIndex(of: lhs) ?? Int.max
        let b = order.firstIndex(of: rhs) ?? Int.max
        return a == b ? lhs < rhs : a < b
    }
}
