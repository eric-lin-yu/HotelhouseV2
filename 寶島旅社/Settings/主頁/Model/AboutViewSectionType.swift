enum AboutViewSectionType: CaseIterable {
    case permissions, systemData, assistance, download, map

    var title: String {
        switch self {
        case .permissions: return "裝置權限"
        case .systemData: return "系統資料"
        case .assistance: return "輔助使用"
        case .download: return "離線資料"
        case .map: return "目前地圖設定"
        }
    }
}

enum HMSettingsPage {
    case home, download, map

    var title: String {
        switch self {
        case .home: return "設定"
        case .download: return "下載"
        case .map: return "地圖"
        }
    }
}

enum AboutViewRowType {
    case appVersion, apiSource, updateDate, hotelCount, downloadData, removeOfflineData
    case locationPermission, downloadSettings, mapSettings, searchRadius, pinStyle, resetMap

    var title: String {
        switch self {
        case .appVersion: return "App 版本"
        case .apiSource: return "資料來源"
        case .updateDate: return "更新日期"
        case .hotelCount: return "目前旅宿總筆數"
        case .removeOfflineData: return "移除離線資料"
        case .downloadData: return "下載／更新離線資料"
        case .locationPermission: return "定位"
        case .downloadSettings: return "下載"
        case .mapSettings: return "地圖"
        case .searchRadius: return "搜尋範圍"
        case .resetMap: return "還原地圖預設值"
        case .pinStyle: return "旅店標記"
        }
    }
}
