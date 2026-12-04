import Foundation
import RealmSwift

/// 個人照片固定存放 Application Support/HotelNotePhotos；資料庫僅保存檔名。
@MainActor
final class HMNotePhotoStore {
    private let realm: Realm
    private let directory: URL

    init(realmManager: RealmManager, directory: URL? = nil) {
        self.realm = realmManager.sharedRealmObjecgt
        self.directory = directory ?? URL.applicationSupportDirectory.appendingPathComponent("HotelNotePhotos", isDirectory: true)
    }

    /// 重試已提交的圖檔刪除；失敗時保留佇列，不影響收藏刪除結果。
    /// 只刪除服務目錄中的單層檔名，仍被其他筆記引用的檔案不移除。
    func removePendingPhotos() throws {
        for pending in Array(self.realm.objects(HMNotePhotoDeletionObject.self)) {
            let name = pending.fileName
            guard !name.isEmpty, name != ".", name != "..", !name.contains("/"), !name.contains("\\") else {
                throw HMHotelNoteStore.StoreError.invalidPhotos
            }
            let isReferenced = self.realm.objects(HMHotelNoteObject.self).contains {
                $0.photoFileNames.contains(name)
            }
            if !isReferenced {
                let url = self.directory.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: url.path) {
                    try FileManager.default.removeItem(at: url)
                }
            }
            try self.realm.write { self.realm.delete(pending) }
        }
    }
}
