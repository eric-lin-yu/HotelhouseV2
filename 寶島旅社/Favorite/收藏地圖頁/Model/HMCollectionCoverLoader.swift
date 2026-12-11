import UIKit
import ImageIO

@MainActor
enum HMCollectionCoverLoader {
    /// 封面順序固定為使用者照片、API 圖片、占位圖；本機只解碼縮圖。
    static func load(localURL: URL?, remoteURL: String?, placeholderName: String = "iconError") async -> UIImage? {
        if let localURL {
            let image = await Task.detached(priority: .utility) {
                guard let source = CGImageSourceCreateWithURL(localURL as CFURL, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 240
                      ] as CFDictionary) else { return UIImage?.none }
                return UIImage(cgImage: image)
            }.value
            if let image { return image }
        }
        guard !Task.isCancelled else { return nil }
        if let remoteURL, !remoteURL.isEmpty {
            let loader = UIImageView()
            if let image = await loader.loadImage(from: remoteURL) { return image }
        }
        return UIImage(named: placeholderName)
    }
}
