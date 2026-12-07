import UIKit

final class HMHotelNoteAddPhotoCollectionViewCell: UICollectionViewCell {
    @IBOutlet private weak var titleLabel: UILabel!
    private let dashLayer = CAShapeLayer()

    override func awakeFromNib() {
        super.awakeFromNib()
        self.contentView.layer.addSublayer(self.dashLayer)
        self.dashLayer.fillColor = UIColor.clear.cgColor
        self.dashLayer.lineDashPattern = [4, 3]
        self.isAccessibilityElement = true
        self.accessibilityTraits = .button
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.dashLayer.frame = self.contentView.bounds
        self.dashLayer.strokeColor = UIColor.tertiaryLabel.cgColor
        self.dashLayer.path = UIBezierPath(roundedRect: self.contentView.bounds.insetBy(dx: 1, dy: 1), cornerRadius: 12).cgPath
    }

    /// 滿額或讀取期間保留新增格，改為不可選取的提示。
    func configure(isEnabled: Bool, isLoading: Bool) {
        self.titleLabel.text = isLoading ? "載入中" : (isEnabled ? "新增" : "已滿")
        self.contentView.alpha = isEnabled ? 1 : 0.5
        self.accessibilityLabel = isLoading ? "照片載入中" : (isEnabled ? "新增照片" : "已達 9 張照片上限")
        self.accessibilityTraits = isEnabled ? .button : [.button, .notEnabled]
    }
}
