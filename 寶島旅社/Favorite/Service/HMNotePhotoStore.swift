import Foundation
import UIKit
import ImageIO
import UniformTypeIdentifiers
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

    /// 注入隔離資料庫與圖檔目錄。
    init(realm: Realm, directory: URL) {
        self.realm = realm
        self.directory = directory
    }

    /// 背景編碼與原子寫入新增照片；成功後才允許筆記引用檔名。
    func persistPhotos(_ photos: [HMHotelNotePhoto]) async throws {
        guard !photos.isEmpty else { return }
        let directory = self.directory
        try await Task.detached(priority: .utility) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for photo in photos {
                guard !photo.id.isEmpty, photo.id != ".", photo.id != "..",
                      !photo.id.contains("/"), !photo.id.contains("\\") else {
                    throw CocoaError(.fileWriteInvalidFileName)
                }
                let url = directory.appendingPathComponent(photo.id)
                if FileManager.default.fileExists(atPath: url.path) { continue }
                guard let image = photo.image, let data = image.jpegData(compressionQuality: 0.85) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                try data.write(to: url, options: .atomic)
            }
        }.value
    }

    /// 寫入失敗時記錄尚未被筆記引用的新增檔案，沿用待刪除佇列重試清理。
    func discardUncommittedPhotos(_ names: [String]) throws {
        try self.realm.write {
            for name in names {
                guard !self.realm.objects(HMHotelNoteObject.self).contains(where: { $0.photoFileNames.contains(name) }) else { continue }
                let pending = HMNotePhotoDeletionObject()
                pending.fileName = name
                self.realm.add(pending, update: .modified)
            }
        }
        try self.removePendingPhotos()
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


// MARK: - 影像讀取（不寫入檔案）
extension HMNotePhotoStore {
    /// 從選取器暫時檔案直接縮圖，避免將原尺寸照片全部解碼至記憶體。
    nonisolated static func loadImage(from provider: NSItemProvider) async throws -> UIImage {
        try await withCheckedThrowingContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, error in
                guard let url, let image = Self.downsample(url: url) else {
                    continuation.resume(throwing: error ?? CocoaError(.fileReadCorruptFile))
                    return
                }
                continuation.resume(returning: image)
            }
        }
    }

    /// 讀取既有筆記照片；只接受單層檔名。
    nonisolated static func loadStoredImage(fileName: String) async -> UIImage? {
        guard !fileName.isEmpty, fileName != ".", fileName != "..",
              !fileName.contains("/"), !fileName.contains("\\") else { return nil }
        return await Task.detached(priority: .userInitiated) {
            let url = URL.applicationSupportDirectory.appendingPathComponent("HotelNotePhotos", isDirectory: true)
                .appendingPathComponent(fileName)
            return Self.downsample(url: url)
        }.value
    }

    /// 限制預覽最長邊為 1600 像素，並套用來源方向資訊。
    nonisolated private static func downsample(url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// 將相機影像縮至與選取器相同的預覽尺寸。
    nonisolated static func prepareCameraImage(_ image: UIImage) async -> UIImage {
        await Task.detached(priority: .userInitiated) {
            let ratio = min(1, 1600 / max(image.size.width, image.size.height))
            let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }.value
    }
}
