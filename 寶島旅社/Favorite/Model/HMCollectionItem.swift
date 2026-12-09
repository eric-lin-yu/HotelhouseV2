import Foundation

/// 收藏列表與地圖共用的值型別資料，不讓 Cell 持有 Realm 物件。
struct HMCollectionItem {
    let hotel: Hotel
    let note: HMHotelNote?
    let collectedAt: Date?

    var region: String {
        let value = (self.hotel.region ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "其他" : value.replacingOccurrences(of: "台", with: "臺")
    }

    /// 僅移除已確認的分類尾綴；完整名稱仍保留在 Hotel 供詳細頁使用。
    var displayName: String {
        let value = self.hotel.name.replacingOccurrences(
            of: #"\s*[（(]HOTEL[）)]\s*$"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? self.hotel.name : value
    }

    var typeTitle: String { self.hotel.hotelClass.description }
    var hasNote: Bool { self.note?.hasNote == true }
    var rating: Int? { self.note?.rating }
    var tags: [String] { self.note?.tags ?? [] }

    /// 搜尋值統一台／臺、大小寫與前後空白。
    static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "台", with: "臺")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "zh_TW"))
    }

    /// 以單一關鍵字比對旅宿、地區、地址與個人文字內容。
    func matches(keyword: String) -> Bool {
        let query = Self.normalized(keyword)
        guard !query.isEmpty else { return true }
        let values = [self.hotel.name, self.region, self.hotel.town ?? "", self.hotel.add ?? "",
                self.note?.text ?? "", self.note?.roomType ?? ""] + self.tags
        return values.contains { Self.normalized($0).contains(query) }
    }
}
