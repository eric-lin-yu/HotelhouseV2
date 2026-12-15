import UIKit

struct HMSearchCapsuleItem {
    let title: String
    let keyword: String
}

@MainActor
protocol HMSearchCapsuleGroupViewDelegate: AnyObject {
    func onCapsuleAction(_ item: HMSearchCapsuleItem)
}

/// 共用膠囊區塊；容器與按鈕外觀由 XIB 維護，依資料建立水平列或網格。
final class HMSearchCapsuleGroupView: CustomView {
    enum Layout {
        case horizontal
        case grid(columns: Int)
    }

    @IBOutlet private weak var stackView: UIStackView!
    @IBOutlet private var stackWidthConstraint: NSLayoutConstraint!
    weak var delegate: HMSearchCapsuleGroupViewDelegate?
    private var rowCount = 1
    private var buttons: [UIButton] = []

    override var intrinsicContentSize: CGSize {
        let height = self.buttons.map {
            $0.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
        }.max() ?? 44
        return CGSize(width: UIView.noIntrinsicMetric,
                      height: CGFloat(self.rowCount) * max(44, height) + CGFloat(max(0, self.rowCount - 1)) * (self.stackView?.spacing ?? 8))
    }

    /// 以共用 XIB 按鈕呈現項目；資料改變時移除舊事件與視圖。
    /// - Parameters:
    ///   - items: 顯示文字與選取後回報的查詢文字。
    ///   - layout: 水平捲動或指定欄數的網格。
    func configure(items: [HMSearchCapsuleItem], layout: Layout) {
        self.stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        self.buttons.removeAll()
        let columns: Int
        switch layout {
        case .horizontal:
            columns = max(1, items.count)
            self.stackView.axis = .horizontal
            self.stackWidthConstraint.isActive = false
        case .grid(let count):
            columns = max(1, count)
            self.stackView.axis = .vertical
            self.stackWidthConstraint.isActive = true
        }
        self.rowCount = items.isEmpty ? 0 : (items.count + columns - 1) / columns
        let nib = UINib(nibName: "HMSearchCapsuleButton", bundle: Bundle(for: Self.self))
        for start in stride(from: 0, to: items.count, by: columns) {
            let row: UIStackView
            switch layout {
            case .horizontal:
                row = self.stackView
            case .grid:
                row = UIStackView()
                row.axis = .horizontal
                row.spacing = self.stackView.spacing
                row.distribution = .fillEqually
                self.stackView.addArrangedSubview(row)
            }
            let end = min(start + columns, items.count)
            for item in items[start..<end] {
                guard let button = nib.instantiate(withOwner: nil).first as? UIButton else { continue }
                button.translatesAutoresizingMaskIntoConstraints = false
                button.configuration?.title = item.title
                button.accessibilityLabel = "搜尋 \(item.keyword)"
                button.addAction(UIAction { [weak self] _ in
                    self?.delegate?.onCapsuleAction(item)
                }, for: .touchUpInside)
                self.buttons.append(button)
                row.addArrangedSubview(button)
            }
            if case .grid = layout {
                for _ in end..<(start + columns) { row.addArrangedSubview(UIView()) }
            }
        }
        self.invalidateIntrinsicContentSize()
    }
}
