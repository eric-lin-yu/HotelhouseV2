import UIKit

/// 固定於筆記頁表格上方；內容與高度由 XIB 的 Auto Layout 決定。
final class HMHotelNoteHeaderView: CustomView {
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var subtitleLabel: UILabel!

    override var intrinsicContentSize: CGSize {
        guard let content = self.subviews.first else { return super.intrinsicContentSize }
        let width = max(1, self.bounds.width)
        let height = content.systemLayoutSizeFitting(CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if self.bounds.width != self.measuredWidth {
            self.measuredWidth = self.bounds.width
            self.invalidateIntrinsicContentSize()
        }
    }

    private var measuredWidth: CGFloat = 0

    /// 更新旅宿資訊，並將 XIB 內容高度傳遞給外層固定表頭。
    func configure(title: String, subtitle: String) {
        self.titleLabel.text = title
        self.subtitleLabel.text = subtitle
        self.invalidateIntrinsicContentSize()
    }
}
