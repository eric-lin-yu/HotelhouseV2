import Foundation
import RealmSwift

/// 筆記讀寫在主執行緒串行處理；圖檔匯入由照片服務負責。
@MainActor
final class HMHotelNoteStore {
    enum StoreError: LocalizedError {
        case collectionRemoved, staleDraft, invalidRating, invalidCost, invalidPhotos

        var errorDescription: String? {
            switch self {
            case .collectionRemoved:
                return "這間旅宿已取消收藏，無法儲存筆記。"
            case .staleDraft:
                return "筆記已有更新，請重新開啟後再編輯。"
            case .invalidRating:
                return "評分須為 1 至 5 星，或取消評分。"
            case .invalidCost:
                return "請輸入有效住宿花費，金額不可為負數且最多兩位小數。"
            case .invalidPhotos:
                return "照片資料無效，最多可加入 9 張照片。"
            }
        }
    }

    private let realm: Realm

    init(realmManager: RealmManager) {
        self.realm = realmManager.sharedRealmObjecgt
    }

    /// 注入隔離的 Realm，供驗證與獨立資料來源使用。
    init(realm: Realm) {
        self.realm = realm
    }

    /// 讀取筆記或空白草稿；未收藏時拋出錯誤，不自動新增收藏。
    func fetchNote(hotelID: String) throws -> HMHotelNote {
        guard let collection = self.realm.object(ofType: RLM_CollectionsHotels.self, forPrimaryKey: hotelID) else {
            throw StoreError.collectionRemoved
        }
        return self.realm.object(ofType: HMHotelNoteObject.self, forPrimaryKey: hotelID)?.snapshot()
            ?? HMHotelNote(hotelID: hotelID, collectionID: collection.collectionID)
    }

    /// 儲存完整草稿並回傳新版本；呼叫端須採用回傳版本後才能再次儲存。
    /// 收藏已刪除／重建或草稿版本過期時拒絕寫入，防止延遲工作復活舊資料。
    @discardableResult
    func save(_ draft: HMHotelNote) throws -> HMHotelNote {
        guard draft.rating.map({ (1...5).contains($0) }) ?? true else { throw StoreError.invalidRating }
        guard draft.costMinorUnits.map({ $0 >= 0 }) ?? true else { throw StoreError.invalidCost }
        guard draft.photoFileNames.count <= 9,
              Set(draft.photoFileNames).count == draft.photoFileNames.count,
              draft.photoFileNames.allSatisfy({
                  !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/") && !$0.contains("\\")
              }) else { throw StoreError.invalidPhotos }
        var saved = draft
        try self.realm.write {
            guard let collection = self.realm.object(ofType: RLM_CollectionsHotels.self, forPrimaryKey: draft.hotelID),
                  collection.collectionID == draft.collectionID else { throw StoreError.collectionRemoved }
            let existing = self.realm.object(ofType: HMHotelNoteObject.self, forPrimaryKey: draft.hotelID)
            guard (existing?.revision ?? 0) == draft.revision else { throw StoreError.staleDraft }
            let object = existing ?? HMHotelNoteObject()
            let now = Date()
            if existing == nil { object.hotelID = draft.hotelID }
            object.collectionID = draft.collectionID
            object.rating = draft.rating
            object.text = draft.text
            object.tags.removeAll()
            var seen = Set<String>()
            let tags = draft.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && seen.insert($0).inserted }
            object.tags.append(objectsIn: tags)
            let removedPhotos = Set(object.photoFileNames).subtracting(draft.photoFileNames)
            for name in removedPhotos {
                let pending = HMNotePhotoDeletionObject()
                pending.fileName = name
                self.realm.add(pending, update: .modified)
            }
            object.photoFileNames.removeAll()
            object.photoFileNames.append(objectsIn: draft.photoFileNames)
            object.checkInDate = draft.checkInDate
            object.costMinorUnits = draft.costMinorUnits
            object.roomType = draft.roomType.trimmingCharacters(in: .whitespacesAndNewlines)
            object.nights = draft.nights
            object.companion = draft.companion
            object.createdAt = existing?.createdAt ?? now
            object.updatedAt = now
            object.revision = draft.revision + 1
            if existing == nil { self.realm.add(object) }
            saved = object.snapshot()
        }
        return saved
    }
}
