import UIKit

@MainActor
protocol HMCollectionFilterViewDelegate: AnyObject {
    /// 回報膠囊選取，不由 View 處理篩選規則。
    func onFilterAction(_ filter: HMCollectionFilter)
}

/// 水平捲動膠囊列；重新設定時保留捲動位置。
final class HMCollectionFilterView: CustomView {
    weak var delegate: HMCollectionFilterViewDelegate?
    @IBOutlet private weak var scrollView: UIScrollView!
    @IBOutlet private weak var stackView: UIStackView!
    private var filters: [HMCollectionFilter] = []

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric,
               height: max(44, UIFont.preferredFont(forTextStyle: .subheadline).lineHeight + 20) + 8)
    }

    /// 只有選項集合改變才重建按鈕，其餘更新數量與選取樣式。
    func configure(options: [HMCollectionFilterOption]) {
        let nextFilters = options.map(\.filter)
        if self.filters != nextFilters {
            self.stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.filters = nextFilters
            for filter in nextFilters {
                let button = UIButton(type: .system)
                button.addAction(UIAction { [weak self] _ in
                    self?.delegate?.onFilterAction(filter)
                }, for: .touchUpInside)
                self.stackView.addArrangedSubview(button)
            }
        }
        
        for (view, option) in zip(self.stackView.arrangedSubviews, options) {
            guard let button = view as? UIButton else { continue }
            var configuration = UIButton.Configuration.filled()
            configuration.title = "\(option.filter.title) \(option.count)"
            configuration.cornerStyle = .capsule
            configuration.background.strokeColor = option.isSelected ? .sageGreen : .separator
            configuration.background.strokeWidth = 1
            configuration.baseBackgroundColor = option.isSelected ? .sageGreen : .secondarySystemGroupedBackground
            configuration.baseForegroundColor = option.isSelected ? .white : .label
            configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
            configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var result = incoming
                result.font = .preferredFont(forTextStyle: .subheadline)
                return result
            }
            button.configuration = configuration
            button.accessibilityLabel = "\(option.filter.title)，\(option.count) 間"
            button.accessibilityTraits = option.isSelected ? [.button, .selected] : .button
        }
        self.invalidateIntrinsicContentSize()
    }
}
