import UIKit
import MapKit

/// 兩個地圖共用的狀態圖針；選中時放大並顯示摘要。
final class HMHotelMapAnnotationView: MKAnnotationView {
    private let symbolView = UIImageView()
    private let summaryLabel = UILabel()
    private let summaryContainer = UIView()
    private let summaryEffectView = UIVisualEffectView()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        self.addSubview(self.symbolView)
        self.addSubview(self.summaryContainer)
        
        self.summaryContainer.addSubview(self.summaryEffectView)
        self.summaryEffectView.contentView.addSubview(self.summaryLabel)
        self.summaryContainer.isUserInteractionEnabled = false
        self.summaryContainer.layer.cornerRadius = 12
        self.summaryContainer.layer.borderWidth = 1
        self.summaryContainer.layer.shadowColor = UIColor.black.cgColor
        self.summaryContainer.layer.shadowOpacity = 0.22
        self.summaryContainer.layer.shadowRadius = 4
        self.summaryContainer.layer.shadowOffset = CGSize(width: 0, height: 2)
        self.summaryEffectView.layer.cornerRadius = 12
        self.summaryEffectView.clipsToBounds = true
        
        self.symbolView.contentMode = .center
        self.symbolView.layer.borderWidth = 2
        self.symbolView.clipsToBounds = true
        
        self.summaryLabel.font = .systemFont(ofSize: 12, weight: .medium)
        self.summaryLabel.textAlignment = .center
        self.summaryLabel.textColor = .label
        self.summaryLabel.backgroundColor = .clear
        self.configureSummaryMaterial()
        self.collisionMode = .circle
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// 玻璃材質搭配邊框與陰影；舊系統或降低透明度時使用不透明底色。
    private func configureSummaryMaterial() {
        self.summaryContainer.layer.borderColor = UIColor.label.withAlphaComponent(0.3).cgColor
        if #available(iOS 26.0, *), !UIAccessibility.isReduceTransparencyEnabled {
            if self.summaryEffectView.effect == nil {
                let glass = UIGlassEffect(style: .regular)
                glass.isInteractive = false
                self.summaryEffectView.effect = glass
            }
            self.summaryEffectView.backgroundColor = .clear
        } else {
            self.summaryEffectView.effect = nil
            self.summaryEffectView.backgroundColor = .systemBackground
        }
    }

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
        
        self.summaryContainer.frame = CGRect(x: 0, y: diameter + 4, width: width, height: 24)
        self.summaryEffectView.frame = self.summaryContainer.bounds
        self.summaryLabel.frame = self.summaryContainer.bounds.insetBy(dx: 8, dy: 0)
        self.summaryContainer.layer.shadowPath = UIBezierPath(roundedRect: self.summaryContainer.bounds, cornerRadius: 12).cgPath
        self.configureSummaryMaterial()
        self.summaryLabel.text = model.summary
        self.summaryContainer.isHidden = !selected
        self.centerOffset = CGPoint(x: 0, y: selected ? 14 : 0)
        self.displayPriority = selected ? .required : .defaultLow
        self.zPriority = selected ? .max : .defaultUnselected
        self.accessibilityLabel = "\(model.title)，\(model.summary)"
    }
}
