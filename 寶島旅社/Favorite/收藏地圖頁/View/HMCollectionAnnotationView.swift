import UIKit
import MapKit

/// 小針區分筆記狀態，街區尺度顯示封面，選取時顯示個人評分摘要。
final class HMCollectionAnnotationView: MKAnnotationView {
    private let coverView = UIImageView()
    private let summaryLabel = UILabel()
    private var imageTask: Task<Void, Never>?
    private var coverKey = ""
    private var requestID = UUID()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        self.addSubview(self.coverView)
        self.addSubview(self.summaryLabel)
        self.coverView.contentMode = .scaleAspectFill
        self.coverView.clipsToBounds = true
        self.coverView.layer.borderWidth = 2
        self.summaryLabel.font = .systemFont(ofSize: 12, weight: .medium)
        self.summaryLabel.textAlignment = .center
        self.summaryLabel.textColor = .label
        self.summaryLabel.backgroundColor = .secondarySystemBackground
        self.summaryLabel.layer.cornerRadius = 10
        self.summaryLabel.clipsToBounds = true
        self.collisionMode = .circle
        // 群聚識別維持固定，避免在 MapKit 選取／群聚回呼中修改索引鍵。
        self.clusteringIdentifier = "HMFavorite"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    deinit { self.imageTask?.cancel() }

    override func prepareForReuse() {
        super.prepareForReuse()
        self.imageTask?.cancel()
        self.coverKey = ""
        self.requestID = UUID()
        self.coverView.image = nil
    }

    /// 只在照片來源改變時重新載入；群聚識別固定，選取只改變外觀與顯示優先度。
    func configure(with model: HMHotelMapCellModel, selected: Bool, showsPhoto: Bool) {
        let diameter: CGFloat = selected ? 44 : (showsPhoto ? 36 : 26)
        let width: CGFloat = selected ? 160 : diameter
        self.bounds = CGRect(x: 0, y: 0, width: width, height: diameter + (selected ? 28 : 0))
        self.coverView.frame = CGRect(x: (width - diameter) / 2, y: 0, width: diameter, height: diameter)
        self.coverView.layer.cornerRadius = diameter / 2
        self.coverView.layer.borderColor = (selected ? UIColor.systemBlue : UIColor.secondaryLabel).cgColor
        self.coverView.backgroundColor = selected ? .systemBlue : .secondarySystemBackground
        self.coverView.tintColor = selected ? .white : (model.hasNote ? .systemBlue : .secondaryLabel)
        self.summaryLabel.frame = CGRect(x: 0, y: diameter + 4, width: width, height: 24)
        self.summaryLabel.text = model.pinSummary
        self.summaryLabel.isHidden = !selected
        self.centerOffset = CGPoint(x: 0, y: selected ? 14 : 0)
        self.displayPriority = selected ? .required : .defaultLow
        self.zPriority = selected ? .max : .defaultUnselected
        self.accessibilityLabel = "\(model.titleText)，\(model.pinSummary)"
        let key = showsPhoto ? "\(model.localCoverURL?.absoluteString ?? "")|\(model.remoteCoverURL ?? "")" : "symbol-\(selected)-\(model.hasNote)"
        guard self.coverKey != key else { return }
        self.coverKey = key
        self.imageTask?.cancel()
        self.requestID = UUID()
        self.coverView.contentMode = showsPhoto ? .scaleAspectFill : .center
        self.coverView.image = UIImage(systemName: selected ? "star.fill" : (model.hasNote ? "pencil" : "mappin"))
        guard showsPhoto else { return }
        let id = self.requestID
        self.imageTask = Task { [weak self] in
            let image = await HMCollectionCoverLoader.load(localURL: model.localCoverURL, remoteURL: model.remoteCoverURL, placeholderName: "口罩P助")
            guard !Task.isCancelled, let self, self.requestID == id else { return }
            self.coverView.image = image
        }
    }
}
