import Foundation

enum HMMapRadius: Int, CaseIterable {
    case small = 500
    case medium = 1000
    case large = 3000

    var title: String {
        switch self {
        case .small: return "小・500 公尺"
        case .medium: return "中・1 公里"
        case .large: return "大・3 公里"
        }
    }
}

enum HMMapPinStyle: String, CaseIterable {
    case bed, building, location

    var title: String {
        switch self {
        case .bed: return "床鋪"
        case .building: return "建築"
        case .location: return "定位"
        }
    }

    /// HMIcon 資源名稱；不影響已儲存的樣式識別。
    var imageName: String {
        switch self {
        case .bed: return "ic_bed"
        case .building: return "ic_building-filled"
        case .location: return "ic_pin"
        }
    }
}

extension Notification.Name {
    static let hmMapPreferencesDidChange = Notification.Name("hmMapPreferencesDidChange")
}

@MainActor
final class HMMapPreferences {
    static let shared = HMMapPreferences()
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var radius: HMMapRadius {
        HMMapRadius(rawValue: self.defaults.integer(forKey: "hm_map_radius")) ?? .medium
    }

    var pinStyle: HMMapPinStyle {
        HMMapPinStyle(rawValue: self.defaults.string(forKey: "hm_map_pin") ?? "") ?? .bed
    }

    /// 保存探索範圍並通知地圖重新篩選。
    /// - Parameter radius: 預設距離選項。
    func setRadius(_ radius: HMMapRadius) {
        self.defaults.set(radius.rawValue, forKey: "hm_map_radius")
        NotificationCenter.default.post(name: .hmMapPreferencesDidChange, object: self)
    }

    /// 保存一般旅店圖示，收藏旅店保留愛心識別。
    /// - Parameter style: 圖示樣式。
    func setPinStyle(_ style: HMMapPinStyle) {
        self.defaults.set(style.rawValue, forKey: "hm_map_pin")
        NotificationCenter.default.post(name: .hmMapPreferencesDidChange, object: self)
    }

    /// 還原地圖偏好，不影響定位權限與旅宿資料。
    func reset() {
        self.defaults.removeObject(forKey: "hm_map_radius")
        self.defaults.removeObject(forKey: "hm_map_pin")
        NotificationCenter.default.post(name: .hmMapPreferencesDidChange, object: self)
    }
}
