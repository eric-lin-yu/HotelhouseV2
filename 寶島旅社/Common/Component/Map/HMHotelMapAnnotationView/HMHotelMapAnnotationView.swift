import UIKit
import MapKit

/// 兩個地圖共用的狀態圖針；選中時放大並顯示摘要。
final class HMHotelMapAnnotationView: MKAnnotationView {
    private let symbolView = UIImageView()
    private let summaryLabel = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        self.addSubview(self.symbolView)
        self.addSubview(self.summaryLabel)
        self.symbolView.contentMode = .center
        self.symbolView.layer.borderWidth = 2
        self.symbolView.clipsToBounds = true
        self.summaryLabel.font = .systemFont(ofSize: 12, weight: .medium)
        self.summaryLabel.textAlignment = .center
        self.summaryLabel.textColor = .label
        self.summaryLabel.backgroundColor = .secondarySystemBackground
        self.summaryLabel.layer.cornerRadius = 10
        self.summaryLabel.clipsToBounds = true
        self.collisionMode = .circle
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// 收藏頁使用個人評分摘要，照片保留於卡片。
    func configure(with model: HMHotelMapCellModel, selected: Bool, showsPhoto: Bool) {
        self.configure(title: model.titleText, summary: model.pinSummary, isFavorited: true,
                       hasNote: model.hasNote, selected: selected)
    }

    /// 依收藏、筆記與選取狀態呈現圖示，不改變 MapKit 群聚識別。
    func configure(title: String, summary: String, isFavorited: Bool, hasNote: Bool, selected: Bool) {
        let diameter: CGFloat = selected ? 44 : 28
        let width: CGFloat = selected ? 160 : diameter
        self.bounds = CGRect(x: 0, y: 0, width: width, height: diameter + (selected ? 28 : 0))
        self.symbolView.frame = CGRect(x: (width - diameter) / 2, y: 0, width: diameter, height: diameter)
        self.symbolView.layer.cornerRadius = diameter / 2
        let color: UIColor = isFavorited ? .orangeRed : .secondaryLabel
        self.symbolView.layer.borderColor = UIColor.systemBackground.cgColor
        self.symbolView.backgroundColor = selected ? color : .systemBackground
        self.symbolView.tintColor = selected ? .white : color
        self.symbolView.image = UIImage(systemName: hasNote ? "pencil" : (isFavorited ? "heart" : "bed.double"))
        self.summaryLabel.frame = CGRect(x: 0, y: diameter + 4, width: width, height: 24)
        self.summaryLabel.text = summary
        self.summaryLabel.isHidden = !selected
        self.centerOffset = CGPoint(x: 0, y: selected ? 14 : 0)
        self.displayPriority = selected ? .required : .defaultLow
        self.zPriority = selected ? .max : .defaultUnselected
        self.accessibilityLabel = "\(title)，\(summary)"
    }
}
