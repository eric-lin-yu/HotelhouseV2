import UIKit

// MARK: - HMMapSettingsViewModelDelegate
protocol HMMapSettingsViewModelDelegate: AnyObject {
    func mapSettingsDidUpdate()
}

struct HMMapSettingsViewModelTableViewSectionModel {
    var sectionType: HMMapSettingsViewModelSectionType
    var title: String
    var rows: [HMMapSettingsViewModelTableViewRowModel]
}

// MARK: - TableView ViewRowModel
struct HMMapSettingsViewModelTableViewRowModel {
    var cellType: Int = 0
    var cellModel: Any?
}

// MARK: - HMSettingsViewModelSectionType
enum HMMapSettingsViewModelSectionType: Int {
    /// 地圖設定
    case map
}

// MARK: - HMSettingsViewModelCellType
enum HMMapSettingsViewModelCellType: Int {
    /// 搜尋範圍
    case searchRadius
    
    /// 旅店標記
    case pinStyle
  
    /// 還原地圖預設值
    case resetMap
}

@MainActor
final class HMMapSettingsViewModel {
    private var sections: [HMMapSettingsViewModelTableViewSectionModel] = []

    let mapPreferences: HMMapPreferences
    weak var delegate: HMMapSettingsViewModelDelegate?

    init(mapPreferences: HMMapPreferences) {
        self.mapPreferences = mapPreferences
        self.refresh()
    }

    /// 依目前地圖偏好更新設定列。
    func refresh() {
        self.buildViewModel()
        self.delegate?.mapSettingsDidUpdate()
    }

    /// 保存探索距離並刷新設定。
    /// - Parameter radius: 使用者選取的距離。
    func setMapRadius(_ radius: HMMapRadius) {
        self.mapPreferences.setRadius(radius)
        self.refresh()
    }

    /// 保存一般旅店標記並刷新設定。
    /// - Parameter style: 使用者選取的圖示。
    func setMapPinStyle(_ style: HMMapPinStyle) {
        self.mapPreferences.setPinStyle(style)
        self.refresh()
    }

    /// 還原地圖偏好。
    func resetMapPreferences() {
        self.mapPreferences.reset()
        self.refresh()
    }
}

// MARK: - TableView ViewModel Getter
extension HMMapSettingsViewModel {
    func numberOfSections() -> Int {
        return self.sections.count
    }
    
    func numberOfRows(in section: Int) -> Int {
        return self.sections[section].rows.count
    }
    
    func sectionTitle(at section: Int) -> String {
        guard section < self.sections.count else { return "" }
        return self.sections[section].title
    }
    
    func rowModelAtIndexPath(_ indexPath: IndexPath) -> HMMapSettingsViewModelTableViewRowModel? {
        guard indexPath.section < self.sections.count,
              indexPath.row < self.sections[indexPath.section].rows.count else {
            return nil
        }
        return self.sections[indexPath.section].rows[indexPath.row]
    }
}

// MARK: - Private
extension HMMapSettingsViewModel {
    
    private func buildViewModel() {
        self.sections.removeAll()
        
        self.appendSection(.map, title: "離線資料", cellTypes: [.searchRadius, .pinStyle, .resetMap])
    }
    
    /// 新增設定頁面的 Section 與其對應的 Cell ViewModel 列表。
    /// - Parameters:
    ///   - sectionType: Section 的類型分類（例如：`notificationsAndReminders`）。
    ///   - title: Section 的標題名稱。
    ///   - cellTypes: 該 Section 內包含的 Cell 類型陣列。若陣列為空則直接 Ignore 不處理。
    private func appendSection(_ sectionType: HMMapSettingsViewModelSectionType,
                               title: String,
                               cellTypes: [HMMapSettingsViewModelCellType]) {
        guard !cellTypes.isEmpty else { return }
        let rows = cellTypes.map {
            self.createViewModel($0)
        }
        self.sections.append(HMMapSettingsViewModelTableViewSectionModel(sectionType: sectionType, title: title, rows: rows))
    }
    
    private func createViewModel(_ cellType: HMMapSettingsViewModelCellType) -> HMMapSettingsViewModelTableViewRowModel {
        let model: Any
        
        switch cellType {
        case .searchRadius:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "預設搜尋範圍"
            cellModel.rightText = self.mapPreferences.radius.title
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .pinStyle:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "旅宿標記圖案"
            cellModel.rightText = self.mapPreferences.pinStyle.title
            cellModel.cellStyle = .arrow
            model = cellModel
            
        case .resetMap:
            let cellModel = HMSettingTableViewCellModel()
            cellModel.titleText = "還原地圖預設值"
            cellModel.cellStyle = .arrow
            model = cellModel

        }
        return HMMapSettingsViewModelTableViewRowModel(cellType: cellType.rawValue, cellModel: model)
    }
}
