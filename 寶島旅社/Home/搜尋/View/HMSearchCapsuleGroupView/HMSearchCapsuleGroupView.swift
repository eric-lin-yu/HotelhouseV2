import UIKit

struct HMSearchCapsuleItem {
    let title: String
    let keyword: String
}

@MainActor
protocol HMSearchCapsuleGroupViewDelegate: AnyObject {
    func onCapsuleAction(_ item: HMSearchCapsuleItem)
}

final class HMSearchCapsuleGroupView: CustomView {
    enum Layout {
        /// 橫向單列，依內容寬度排列
        case horizontal
        /// 固定欄數等寬填滿
        case grid(columns: Int)
    }

    @IBOutlet private weak var stackView: UIStackView!
    @IBOutlet private var stackWidthConstraint: NSLayoutConstraint!
    weak var delegate: HMSearchCapsuleGroupViewDelegate?
    private var rowCount = 0
    private var buttons: [UIButton] = []
    private var buttonSizes: [CGSize] = []
    private var currentLayout: Layout = .horizontal

    override var intrinsicContentSize: CGSize {
        let height = self.buttonSizes.map(\.height).max() ?? 44
        return CGSize(width: UIView.noIntrinsicMetric,
                      height: CGFloat(self.rowCount) * max(44, height)
                        + CGFloat(max(0, self.rowCount - 1)) * (self.stackView?.spacing ?? 8))
    }

    /// 建立共用 XIB 按鈕；水平列自適應寬、網格等寬。
    /// - Parameters:
    ///   - items: 顯示文字與查詢文字。
    ///   - layout: 排列方式。
    func configure(items: [HMSearchCapsuleItem], layout: Layout) {
        self.clearRows()
        self.buttons.removeAll()
        self.buttonSizes.removeAll()
        self.currentLayout = layout
        let nib = UINib(nibName: "HMSearchCapsuleButton", bundle: Bundle(for: Self.self))
        for item in items {
            guard let button = nib.instantiate(withOwner: nil).first as? UIButton else { continue }
            button.translatesAutoresizingMaskIntoConstraints = false
            button.configuration?.title = item.title
            button.configuration?.titleLineBreakMode = .byTruncatingTail
            button.accessibilityLabel = "搜尋 \(item.keyword)"
            button.addAction(UIAction { [weak self] _ in
                self?.delegate?.onCapsuleAction(item)
            }, for: .touchUpInside)
            self.buttons.append(button)
            // 量測自然高度，提供區塊的自適應高度。
            self.buttonSizes.append(button.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize))
        }
        self.rebuildRows()
    }

    /// 移除舊排列，保留按鈕與事件供重新配置。
    private func clearRows() {
        self.buttons.forEach { $0.removeFromSuperview() }
        self.stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    /// 依指定模式排列按鈕；容器寬度變化交由 Auto Layout 處理。
    private func rebuildRows() {
        self.clearRows()
        self.rowCount = 0
        self.stackView.distribution = .fill

        switch self.currentLayout {
        case .horizontal:
            self.stackView.axis = .horizontal
            self.stackView.alignment = .fill
            self.stackWidthConstraint.isActive = false
            self.buttons.forEach { self.stackView.addArrangedSubview($0) }
            self.rowCount = self.buttons.isEmpty ? 0 : 1

        case .grid(let count):
            let columns = max(1, count)
            self.stackView.axis = .vertical
            self.stackView.alignment = .fill
            self.stackWidthConstraint.isActive = true
            for start in stride(from: 0, to: self.buttons.count, by: columns) {
                let row = self.makeGridRow()
                let end = min(start + columns, self.buttons.count)
                self.buttons[start..<end].forEach { row.addArrangedSubview($0) }
                for _ in end..<(start + columns) { row.addArrangedSubview(UIView()) }
            }
        }
        self.invalidateIntrinsicContentSize()
    }

    /// 建立資料驅動的水平列。
    private func makeGridRow() -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = self.stackView.spacing
        row.distribution = .fillEqually
        self.stackView.addArrangedSubview(row)
        self.rowCount += 1
        return row
    }
}
