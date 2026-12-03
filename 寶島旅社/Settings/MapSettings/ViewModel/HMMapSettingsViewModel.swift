import UIKit

@MainActor
protocol HMMapSettingsViewModelDelegate: AnyObject {
    func mapSettingsDidUpdate()
}

@MainActor
final class HMMapSettingsViewModel {
    private(set) var contents: [(section: AboutViewSectionType, rows: [AboutViewRowModel])] = []
    let mapPreferences: HMMapPreferences
    weak var delegate: HMMapSettingsViewModelDelegate?

    init(mapPreferences: HMMapPreferences) {
        self.mapPreferences = mapPreferences
        self.refresh()
    }

    /// 依目前地圖偏好更新設定列。
    func refresh() {
            self.contents = [(.map, [
                AboutViewRowModel(type: .searchRadius, subtitle: self.mapPreferences.radius.title, isClickable: true),
                AboutViewRowModel(type: .pinStyle, subtitle: self.mapPreferences.pinStyle.title, isClickable: true),
                AboutViewRowModel(type: .resetMap, subtitle: "1 公里／床鋪", isClickable: true)
            ])]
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
        return self.contents.count
    }
    
    func numberOfRows(in section: Int) -> Int {
        return self.contents[section].rows.count
    }
    
    func rowModel(at indexPath: IndexPath) -> AboutViewRowModel {
        return self.contents[indexPath.section].rows[indexPath.row]
    }
}

