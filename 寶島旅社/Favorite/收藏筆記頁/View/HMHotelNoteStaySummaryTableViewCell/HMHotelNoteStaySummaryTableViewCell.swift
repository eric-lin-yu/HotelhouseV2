import UIKit

@MainActor
protocol HMHotelNoteStaySummaryTableViewCellDelegate: AnyObject {
    func onStayExpansionAction()
}

final class HMHotelNoteStaySummaryTableViewCell: UITableViewCell {
    @IBOutlet private weak var cardView: UIView!
    @IBOutlet private weak var toggleButton: UIButton!
    @IBOutlet private weak var summaryLabel: UILabel!
    @IBOutlet private weak var chevronImageView: UIImageView!
    private var isExpanded = false
    weak var delegate: HMHotelNoteStaySummaryTableViewCellDelegate?

    override func layoutSubviews() {
        super.layoutSubviews()
        self.contentView.layoutIfNeeded()
        self.cardView.layer.cornerRadius = self.isExpanded ? 16 : self.cardView.bounds.height / 2
    }

    /// 呈現已填摘要與展開狀態。
    func configure(with model: HMHotelNoteStaySummaryCellModel) {
        let summary = model.summary
        let isExpanded = model.isExpanded
        self.isExpanded = isExpanded
        self.setNeedsLayout()
        self.cardView.backgroundColor = .secondarySystemGroupedBackground
        self.cardView.layer.cornerRadius = isExpanded ? 16 : 24
        self.cardView.layer.maskedCorners = isExpanded ? [.layerMinXMinYCorner, .layerMaxXMinYCorner] :
            [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        self.summaryLabel.text = summary
        self.summaryLabel.textColor = .secondaryLabel
        self.chevronImageView.image = isExpanded
            ? UIImage(named: "ic_chevron-up")?.withRenderingMode(.alwaysTemplate)
            : UIImage(named: "ic_chevron-down")?.withRenderingMode(.alwaysTemplate)
        self.chevronImageView.tintColor = .secondaryLabel
        self.toggleButton.accessibilityLabel = "住宿資訊，" + summary
        self.toggleButton.accessibilityValue = isExpanded ? "已展開" : "已收合"
    }

    /// 回報展開或收合。
    @IBAction private func toggleTapped(_ sender: UIButton) {
        self.delegate?.onStayExpansionAction()
    }
}
