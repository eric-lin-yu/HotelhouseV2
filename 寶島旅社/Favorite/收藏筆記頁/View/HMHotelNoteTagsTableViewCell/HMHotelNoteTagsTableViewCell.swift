import UIKit

@MainActor
protocol HMHotelNoteTagsTableViewCellDelegate: AnyObject {
    func onTagAddAction()
    func onTagRemoveAction(_ tag: String)
}

final class HMHotelNoteTagsTableViewCell: UITableViewCell {
    @IBOutlet private weak var tagsStack: UIStackView!
    @IBOutlet private weak var addContainerView: UIView!
    @IBOutlet private weak var addButton: UIButton!
    @IBOutlet private weak var scrollView: UIScrollView!
    weak var delegate: HMHotelNoteTagsTableViewCellDelegate?
    private var displayedTags: [String] = []
    private let dashLayer = CAShapeLayer()

    override func awakeFromNib() {
        super.awakeFromNib()
        self.dashLayer.fillColor = UIColor.clear.cgColor
        self.dashLayer.lineDashPattern = [3, 3]
        self.addContainerView.layer.addSublayer(self.dashLayer)
        self.addButton.accessibilityLabel = "新增標籤"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.contentView.layoutIfNeeded()
        self.dashLayer.frame = self.addContainerView.bounds
        self.dashLayer.strokeColor = UIColor.tertiaryLabel.cgColor
        self.dashLayer.path = UIBezierPath(roundedRect: self.addContainerView.bounds.insetBy(dx: 1, dy: 1),
                                          cornerRadius: self.addContainerView.bounds.height / 2).cgPath
        for view in self.tagsStack.arrangedSubviews where view !== self.addContainerView {
            view.layer.cornerRadius = view.bounds.height / 2
        }
    }

    /// 新增按鈕永遠在第一筆；只有 X 按鈕可刪除標籤。
    func configure(with model: HMHotelNoteTagsCellModel) {
        let tags = model.tags
        guard self.displayedTags != tags else { return }
        self.displayedTags = tags
        self.tagsStack.arrangedSubviews.filter { $0 !== self.addContainerView }.forEach { $0.removeFromSuperview() }
        for tag in tags {
            let label = UILabel()
            label.text = tag
            label.font = .systemFont(ofSize: 14)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .sageGreen
            
            let close = UIButton(type: .system)
            close.setImage(UIImage(systemName: "xmark"), for: .normal)
            close.tintColor = .sageGreen
            close.accessibilityLabel = "刪除標籤，" + tag
            close.addAction(UIAction { [weak self] _ in self?.delegate?.onTagRemoveAction(tag) }, for: .touchUpInside)
            
            let capsule = UIStackView(arrangedSubviews: [label, close])
            capsule.alignment = .center
            capsule.spacing = 6
            capsule.isLayoutMarginsRelativeArrangement = true
            capsule.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14)
            capsule.backgroundColor = UIColor.sageGreen.withAlphaComponent(0.12)
            
            close.widthAnchor.constraint(equalToConstant: 16).isActive = true
            close.heightAnchor.constraint(equalToConstant: 16).isActive = true
            self.tagsStack.addArrangedSubview(capsule)
        }
        self.scrollView.setContentOffset(.zero, animated: false)
        self.setNeedsLayout()
    }

    /// 開啟標籤輸入視窗。
    @IBAction private func addTapped(_ sender: UIButton) {
        self.delegate?.onTagAddAction()
    }
}
