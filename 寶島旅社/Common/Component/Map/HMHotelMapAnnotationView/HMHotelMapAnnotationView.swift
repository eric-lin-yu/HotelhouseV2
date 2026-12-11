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

    /// 依模型呈現狀態與選取外觀，不修改 MapKit 的群聚識別。
    func configure(with model: HMHotelMapAnnotationModel) {
        let selected = model.isSelected
        let diameter: CGFloat = selected ? 44 : 28
        let width: CGFloat = selected ? 160 : diameter
        self.bounds = CGRect(x: 0, y: 0, width: width, height: diameter + (selected ? 28 : 0))
        self.symbolView.frame = CGRect(x: (width - diameter) / 2, y: 0, width: diameter, height: diameter)
        self.symbolView.layer.cornerRadius = diameter / 2
        let color: UIColor = model.status != .standard ? .orangeRed : .secondaryLabel
        self.symbolView.layer.borderColor = UIColor.systemBackground.cgColor
        self.symbolView.backgroundColor = selected ? color : .systemBackground
        self.symbolView.tintColor = selected ? .white : color
        self.symbolView.image = UIImage(systemName: model.status == .noted ? "pencil" : (model.status == .favorite ? "heart" : "bed.double"))
        self.summaryLabel.frame = CGRect(x: 0, y: diameter + 4, width: width, height: 24)
        self.summaryLabel.text = model.summary
        self.summaryLabel.isHidden = !selected
        self.centerOffset = CGPoint(x: 0, y: selected ? 14 : 0)
        self.displayPriority = selected ? .required : .defaultLow
        self.zPriority = selected ? .max : .defaultUnselected
        self.accessibilityLabel = "\(model.title)，\(model.summary)"
    }
}
