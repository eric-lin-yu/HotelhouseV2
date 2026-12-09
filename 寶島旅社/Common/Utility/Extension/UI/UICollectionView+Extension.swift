import UIKit
import ObjectiveC

extension UICollectionView {
    private static var hmRegisteredCellsKey: UInt8 = 0

    /// 自動註冊 XIB 或程式化 Cell，並取出目前資料源要求的 Cell。
    /// 每個 CollectionView 各自記錄註冊狀態，避免重複註冊。
    func cellAutoIdentifier(_ cellClass: UICollectionViewCell.Type, indexPath: IndexPath) -> UICollectionViewCell {
        let identifier = String(describing: cellClass)
        var identifiers = objc_getAssociatedObject(self, &Self.hmRegisteredCellsKey) as? Set<String> ?? []
        if !identifiers.contains(identifier) {
            let bundle = Bundle(for: cellClass)
            if bundle.path(forResource: identifier, ofType: "nib") != nil {
                self.register(UINib(nibName: identifier, bundle: bundle), forCellWithReuseIdentifier: identifier)
            } else {
                self.register(cellClass, forCellWithReuseIdentifier: identifier)
            }
            identifiers.insert(identifier)
            objc_setAssociatedObject(self, &Self.hmRegisteredCellsKey, identifiers, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
        return self.dequeueReusableCell(withReuseIdentifier: identifier, for: indexPath)
    }
}
