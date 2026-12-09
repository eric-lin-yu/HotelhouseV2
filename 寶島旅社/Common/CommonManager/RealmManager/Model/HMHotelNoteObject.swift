import Foundation
import RealmSwift

/// 與收藏以旅館 ID 關聯；個人內容不混入政府資料模型。
final class HMHotelNoteObject: Object {
    @Persisted(primaryKey: true) var hotelID: String
    @Persisted var collectionID: String
    @Persisted var rating: Int?
    @Persisted var text: String
    @Persisted var tags: List<String>
    @Persisted var photoFileNames: List<String>
    @Persisted var checkInDate: Date?
    @Persisted var costMinorUnits: Int?
    @Persisted var roomType: String
    @Persisted var nights: Int?
    @Persisted var companion: String
    @Persisted var createdAt: Date?
    @Persisted var updatedAt: Date?
    @Persisted var revision: Int

    /// 複製成可供編輯的值型別，避免畫面持有 live Realm 物件。
    func snapshot() -> HMHotelNote {
        HMHotelNote(hotelID: self.hotelID, collectionID: self.collectionID,
                    rating: self.rating, text: self.text, tags: Array(self.tags),
                    photoFileNames: Array(self.photoFileNames), checkInDate: self.checkInDate,
                    costMinorUnits: self.costMinorUnits, roomType: self.roomType, nights: self.nights, companion: self.companion,
                    createdAt: self.createdAt, updatedAt: self.updatedAt, revision: self.revision)
    }
}

/// 與筆記刪除同一筆交易記錄待清理圖檔；清理失敗可於下次重試。
final class HMNotePhotoDeletionObject: Object {
    @Persisted(primaryKey: true) var fileName: String
}
