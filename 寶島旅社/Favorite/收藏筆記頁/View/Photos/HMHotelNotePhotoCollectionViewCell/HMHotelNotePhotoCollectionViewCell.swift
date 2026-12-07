import UIKit

final class HMHotelNotePhotoCollectionViewCell: UICollectionViewCell {
    @IBOutlet private weak var photoImageView: UIImageView!
    @IBOutlet private weak var coverLabel: UILabel!

    override func awakeFromNib() {
        super.awakeFromNib()
        self.contentView.backgroundColor = UIColor.sageGreen.withAlphaComponent(0.15)
        self.contentView.layer.cornerRadius = 12
        self.contentView.clipsToBounds = true
        self.coverLabel.layer.cornerRadius = 8
        self.coverLabel.clipsToBounds = true
        self.isAccessibilityElement = true
        self.accessibilityTraits = .button
    }

    /// 套用照片快照及封面標示。
    func configure(photo: HMHotelNotePhoto, isCover: Bool, position: Int) {
        self.photoImageView.image = photo.image ?? UIImage(systemName: "photo")
        self.photoImageView.contentMode = photo.image == nil ? .scaleAspectFit : .scaleAspectFill
        self.coverLabel.isHidden = !isCover
        self.accessibilityLabel = "照片 \(position)" + (isCover ? "，封面" : "")
        self.accessibilityHint = "點兩下預覽，或使用動作調整排序"
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        self.photoImageView.image = nil
        self.coverLabel.isHidden = true
        self.accessibilityCustomActions = nil
    }
}
