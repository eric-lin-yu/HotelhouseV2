import Foundation

/// 筆記的值型別快照；收藏識別碼與版本用來阻擋過期的延遲儲存。
struct HMHotelNote {
    let hotelID: String
    let collectionID: String
    var rating: Int?
    var text = ""
    var tags: [String] = []
    /// 有順序的檔名，第一張是封面；不保存圖檔或絕對路徑。
    var photoFileNames: [String] = []
    var checkInDate: Date?
    /// 住宿花費以新臺幣「分」保存，避免浮點數誤差。
    var costMinorUnits: Int?
    var roomType = ""
    var nights: Int?
    var companion = ""
    var createdAt: Date?
    var updatedAt: Date?
    var revision = 0

    /// 單獨評分不算已寫筆記。
    var hasNote: Bool {
        !self.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !self.tags.isEmpty || !self.photoFileNames.isEmpty
            || self.checkInDate != nil || self.costMinorUnits != nil
            || !self.roomType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || self.nights != nil || !self.companion.isEmpty
    }
}
