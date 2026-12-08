import UIKit

@MainActor
protocol HMCollectionsHeaderViewDelegate: AnyObject {
    func onSearchAction(_ keyword: String)
    func onFilterAction(_ filter: HMCollectionFilter)
    func onGroupingAction(_ isGrouped: Bool)
    func onSortAction(_ sort: HMCollectionSort)
    func onHeaderLayoutAction()
}

/// 收藏列表的搜尋與篩選 section header；靜態 UI 與 constraints 由 XIB 維護。
final class HMCollectionsHeaderView: CustomView {
    @IBOutlet private weak var searchBar: UISearchBar!
    @IBOutlet private weak var filtersView: HMCollectionFilterView!
    @IBOutlet private weak var sortButton: UIButton!
    @IBOutlet private weak var groupingSwitch: UISwitch!
    @IBOutlet private weak var groupingLabel: UILabel!
    @IBOutlet private weak var optionsStack: UIStackView!

    weak var delegate: HMCollectionsHeaderViewDelegate?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.setupViews()
    }

    /// 設定 XIB 載入後的控制項與事件。
    private func setupViews() {
        self.backgroundColor = .clear
        self.groupingLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.groupingLabel.adjustsFontForContentSizeCategory = true
        self.searchBar.delegate = self
        self.searchBar.searchTextField.font = .preferredFont(forTextStyle: .body)
        self.searchBar.searchTextField.adjustsFontForContentSizeCategory = true
        self.searchBar.searchTextField.accessibilityLabel = "搜尋收藏"
        self.searchBar.setImage(UIImage(named: "iconSearch")?.withRenderingMode(.alwaysTemplate), for: .search, state: .normal)
        self.filtersView.delegate = self
        self.sortButton.showsMenuAsPrimaryAction = true
        self.sortButton.accessibilityLabel = "收藏排序"
        self.groupingSwitch.accessibilityLabel = "依地區分組"
        self.updateTextSize()
        self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (header: HMCollectionsHeaderView, _: UITraitCollection) in
            header.updateTextSize()
            header.delegate?.onHeaderLayoutAction()
        }
    }

    private var measuredWidth: CGFloat = 0

    override var intrinsicContentSize: CGSize {
        guard let content = self.subviews.first else { return super.intrinsicContentSize }
        let size = content.systemLayoutSizeFitting(CGSize(width: max(1, self.bounds.width), height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(size.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if self.measuredWidth != self.bounds.width {
            self.measuredWidth = self.bounds.width
            self.invalidateIntrinsicContentSize()
        }
    }

    /// 更新顯示資料，不覆寫搜尋輸入或膠囊捲動位置。
    func configure(filters: [HMCollectionFilterOption], isGrouped: Bool, sort: HMCollectionSort) {
        self.filtersView.configure(options: filters)
        self.groupingSwitch.isOn = isGrouped
        self.sortButton.setTitle(sort.title + " ▾", for: .normal)
        self.sortButton.menu = UIMenu(children: HMCollectionSort.allCases.map { option in
            UIAction(title: option.title, state: option == sort ? .on : .off) { [weak self] _ in
                self?.delegate?.onSortAction(option)
            }
        })
        self.invalidateIntrinsicContentSize()
        self.setNeedsLayout()
    }

    /// 大字級時排序與分組改為上下排列；摘要與模式控制仍左右對齊。
    private func updateTextSize() {
        let isAccessibility = self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        self.optionsStack.axis = isAccessibility ? .vertical : .horizontal
        self.optionsStack.alignment = isAccessibility ? .leading : .center
        self.filtersView.invalidateIntrinsicContentSize()
    }

    /// 回報分組偏好。
    @IBAction private func groupingChanged(_ sender: UISwitch) {
        self.delegate?.onGroupingAction(sender.isOn)
    }
}

// MARK: - 控制項事件
extension HMCollectionsHeaderView: UISearchBarDelegate, HMCollectionFilterViewDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        self.delegate?.onSearchAction(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    /// 轉交膠囊選取，由 ViewModel 決定篩選規則。
    func onFilterAction(_ filter: HMCollectionFilter) {
        self.delegate?.onFilterAction(filter)
    }
}
