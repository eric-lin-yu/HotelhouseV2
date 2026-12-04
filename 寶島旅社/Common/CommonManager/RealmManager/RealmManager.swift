//
//  RealmConfigurator.swift
//  CathayWalletPodTest
//
//  Created by wistronits on 2023/3/29.
//

import Foundation
import RealmSwift
import UIKit

class RealmManager {
    enum RealmError: Error {
        case createRealmObjectFail
        case collectionNotFound
    }
    
    // MARK: - Property
    static let shard: RealmManager? = makeSharedInstance()
    
    let sharedRealmObjecgt: Realm
    
    // Realm Data異動調整時，Version記得調整
    static let schemaVersion: UInt64 = 3
    
    private let realmConfig: Realm.Configuration
    
    private init() throws {
        do {
            self.realmConfig = RealmManager.createConfigure()
            self.sharedRealmObjecgt = try Realm(configuration: self.realmConfig)
        } catch let error as NSError {
            print(("Error opening realm: \(error.localizedDescription)"))
            throw RealmError.createRealmObjectFail
        }
    }
    
    /// 檢索指定物件類型的 Realm 結果叢集
    /// - Parameter objectType: 指定的物件類型。
    /// - Returns: 指定物件類型的 Realm 結果叢集。
    func objects<ObjectType: Object>(_ objectType: ObjectType.Type) -> Results<ObjectType> {
        return self.sharedRealmObjecgt.objects(objectType)
    }
    
    public func reset() {
        self.sharedRealmObjecgt.invalidate()
    }
    
    
    /// 檢查旅店是否已被收藏
    /// - Parameter id: Hotel id
    /// - Returns: 是否已收藏成功的 Bool
    func isHotelFavorited(id: String) -> Bool {
        let realm = self.sharedRealmObjecgt
        return realm.object(ofType: RLM_CollectionsHotels.self, forPrimaryKey: id) != nil
    }
    
    /// 明確新增收藏；既有收藏不覆寫，避免重設收藏時間或個人內容。
    /// 寫入失敗時拋出錯誤，由呼叫端顯示結果。
    func addHotelToRealm(_ hotel: Hotel) throws {
        guard !self.isHotelFavorited(id: hotel.id) else { return }
        try self.sharedRealmObjecgt.write {
            self.sharedRealmObjecgt.add(RLM_CollectionsHotels(hotel: hotel))
        }
    }

    /// 原子刪除收藏、筆記及 API 圖片物件；不吞掉資料庫錯誤。
    /// 回傳個人照片檔名，供照片服務清理檔案。
    @discardableResult
    func deleteHotelFromRealm(_ hotel: Hotel) throws -> [String] {
        let realm = self.sharedRealmObjecgt
        guard let collection = realm.object(ofType: RLM_CollectionsHotels.self, forPrimaryKey: hotel.id) else {
            throw RealmError.collectionNotFound
        }
        let note = realm.object(ofType: HMHotelNoteObject.self, forPrimaryKey: hotel.id)
        let files = note.map { Array($0.photoFileNames) } ?? []
        try realm.write {
            for file in files {
                let pending = HMNotePhotoDeletionObject()
                pending.fileName = file
                realm.add(pending, update: .modified)
            }
            if let note { realm.delete(note) }
            realm.delete(collection.images)
            realm.delete(collection)
        }
        return files
    }

    /// 注入獨立 Realm，供資料層驗證使用，不更動正式資料庫。
    init(realm: Realm) {
        self.realmConfig = realm.configuration
        self.sharedRealmObjecgt = realm
    }

    /// 取得收藏列表並轉回 Hotel Struct
    func getHotelsFromRealm() -> [Hotel] {
        let results = objects(RLM_CollectionsHotels.self)
        
        return results.map { rlm in
            // 從 List<RLM_HotelImage> 還原回 picture1, 2, 3
            let p1 = rlm.images.count > 0 ? rlm.images[0].url : ""
            let p2 = rlm.images.count > 1 ? rlm.images[1].url : ""
            let p3 = rlm.images.count > 2 ? rlm.images[2].url : ""
            
            return Hotel(
                id: rlm.id,
                name: rlm.name,
                description: rlm.descriptionText,
                region: rlm.region,
                town: rlm.town,
                add: rlm.add,
                zipcode: rlm.zipcode,
                px: rlm.px,
                py: rlm.py,
                hotelClass: HotelClass(rawValue: rlm.hotelClassRawValue) ?? .unknown,
                tel: rlm.tel,
                website: rlm.website,
                totalNumberofRooms: rlm.totalNumberofRooms,
                totalNumberofPeople: rlm.totalNumberofPeople,
                accessibilityRooms: rlm.accessibilityRooms,
                parkingSpace: rlm.parkingSpace,
                parkinginfo: rlm.parkinginfo,
                lowestPrice: rlm.lowestPrice,
                ceilingPrice: rlm.ceilingPrice,
                picture1: p1,
                picture2: p2,
                picture3: p3,
                picdescribe1: rlm.images.count > 0 ? rlm.images[0].imageDescription : "",
                picdescribe2: rlm.images.count > 1 ? rlm.images[1].imageDescription : "",
                picdescribe3: rlm.images.count > 2 ? rlm.images[2].imageDescription : "",
                serviceinfo: rlm.serviceinfo
            )
        }
    }
}

// MARK: - Private

extension RealmManager {
    
    private func write(_ block: (Realm) throws -> Void) throws {
        try self.sharedRealmObjecgt.write {
            try block(sharedRealmObjecgt)
        }
    }
    
    private static func makeSharedInstance() -> RealmManager? {
        do {
            let instance = try RealmManager.init()
            return instance
        } catch {
            // 初始化失敗的錯誤處理邏輯
            print("無法創建 Singleton 實例：\(error)")
            return nil
        }
    }
    
    /// 創建 Realm 資料庫的配置。
    /// - 配置包括：檔案路徑、加密金鑰、模式版本以及資料庫遷移的處理。
    /// - 檔案路徑由 getRealmFolderPath 方法取得，並根據 encryptionKey 的加密 key 來建立對應的資料夾和檔案名稱。
    /// - 加密 key 由 getEncryptionKey 方法取得。
    /// - Returns: Realm 資料庫的配置。
    private static func createConfigure() -> Realm.Configuration {
        let encryptionKey = getEncryptionKey()
        let folderPath = getRealmFolderPath(encryptionKey: encryptionKey)
        
        let config = Realm.Configuration(
            fileURL: URL(fileURLWithPath: folderPath),
            encryptionKey: encryptionKey,
            schemaVersion: schemaVersion,
            migrationBlock: Self.migrate)
        return config
    }
    
    /// 升級收藏識別碼，保留既有主鍵、內容與未知收藏日期；適用 Debug／Release。
    static func migrate(_ migration: Migration, _ oldSchemaVersion: UInt64) {
        if oldSchemaVersion < 3 {
            migration.enumerateObjects(ofType: RLM_CollectionsHotels.className()) { _, newObject in
                newObject?["collectionID"] = UUID().uuidString
                newObject?["collectedAt"] = nil
            }
        }
    }

    /// 取得 Realm 資料庫的儲存路徑。
    /// - 資料庫會根據 encryptionKey 來當作資料夾名稱。
    /// - 資料庫的檔案名稱為 "data.realm"，位於由 encryptionKey 建立的資料夾中。
    /// - 如果資料夾不存在，才會嘗試建立。
    /// - Parameter encryptionKey: 長度為 64 個字節的加密 key，用於建立資料夾名稱。
    /// - Returns: 資料庫檔案的完整路徑。
    private static func getRealmFolderPath(encryptionKey: Data) -> String {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let folderName = encryptionKey.hexString // 使用encryptionKey來建立資料夾名稱
        let folderURL = documentsURL.appendingPathComponent(folderName)
        let filePath = folderURL.appendingPathComponent("data.realm").path
        
        if !FileManager.default.fileExists(atPath: folderURL.path) {
            try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true, attributes: nil)
        }
        return filePath
    }
    
    private static func getEncryptionKey() -> Data {
        let deviceUUID = UIDevice.current.identifierForVendor?.uuidString ?? ""
        let encryptionKey = deviceUUID.strToSha256().map { UInt8($0) }
        
        // 如果 keyData 長度不足 64 個字元，則使用 0x00 填滿至 64 個字元
        var expandedKeyData = Data(count: 64)
        expandedKeyData.withUnsafeMutableBytes { expandedBytes in
            encryptionKey.withUnsafeBufferPointer { keyBytes in
                expandedBytes.baseAddress?.copyMemory(from: keyBytes.baseAddress!, byteCount: min(64, encryptionKey.count))
            }
        }
        return expandedKeyData
    }
    
    private func showToast(_ message: String) {
        UIApplication.shared.topWindow?.showToast(text: message)
    }
}
