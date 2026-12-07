import UIKit

@MainActor
protocol HMCollectionsHeaderViewDelegate: AnyObject {
    func onSearchAction(_ keyword: String)
    func onMapAction()
    func onFilterAction(_ filter: HMCollectionFilter)
    func onGroupingAction(_ isGrouped: Bool)
    func onSortAction(_ sort: HMCollectionSort)
    func onHeaderLayoutAction()
}

/// 整張收藏列表的表頭；靜態 UI 與 constraints 由 XIB 維護。
final class HMCollectionsHeaderView: UIView {
    @IBOutlet private weak var summaryLabel: UILabel!
    @IBOutlet private weak var segmentedControl: UISegmentedControl!
    @IBOutlet private weak var searchBar: UISearchBar!
    @IBOutlet private weak var filtersView: HMCollectionFilterView!
    @IBOutlet private weak var sortButton: UIButton!
    @IBOutlet private weak var groupingSwitch: UISwitch!
    @IBOutlet private weak var groupingLabel: UILabel!
    @IBOutlet private weak var optionsStack: UIStackView!

    weak var delegate: HMCollectionsHeaderViewDelegate?

    override func awakeFromNib() {
        super.awakeFromNib()
        self.summaryLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.summaryLabel.adjustsFontForContentSizeCategory = true
        self.summaryLabel.textColor = .secondaryLabel
        self.groupingLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.groupingLabel.adjustsFontForContentSizeCategory = true
        self.searchBar.delegate = self
        self.searchBar.searchTextField.font = .preferredFont(forTextStyle: .body)
        self.searchBar.searchTextField.adjustsFontForContentSizeCategory = true
        self.searchBar.searchTextField.accessibilityLabel = "搜尋收藏"
        self.searchBar.setImage(UIImage(named: "iconSearch")?.withRenderingMode(.alwaysTemplate), for: .search, state: .normal)
        self.filtersView.delegate = self
        self.segmentedControl.accessibilityLabel = "收藏顯示模式"
        self.sortButton.showsMenuAsPrimaryAction = true
        self.sortButton.accessibilityLabel = "收藏排序"
        self.groupingSwitch.accessibilityLabel = "依地區分組"
        self.updateTextSize()
        self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (header: HMCollectionsHeaderView, _: UITraitCollection) in
            header.updateTextSize()
            header.delegate?.onHeaderLayoutAction()
        }
    }

    /// 更新顯示資料，不覆寫搜尋輸入或膠囊捲動位置。
    func configure(summary: String, filters: [HMCollectionFilterOption], isGrouped: Bool, sort: HMCollectionSort) {
        self.summaryLabel.text = summary
        self.filtersView.configure(options: filters)
        self.groupingSwitch.isOn = isGrouped
        self.sortButton.setTitle(sort.title + " ▾", for: .normal)
        self.sortButton.menu = UIMenu(children: HMCollectionSort.allCases.map { option in
            UIAction(title: option.title, state: option == sort ? .on : .off) { [weak self] _ in
                self?.delegate?.onSortAction(option)
            }
        })
        self.setNeedsLayout()
    }

    /// 大字級時排序與分組改為上下排列；摘要與模式控制仍左右對齊。
    private func updateTextSize() {
        let isAccessibility = self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        self.optionsStack.axis = isAccessibility ? .vertical : .horizontal
        self.optionsStack.alignment = isAccessibility ? .leading : .center
        self.filtersView.invalidateIntrinsicContentSize()
    }

    /// 地圖以獨立畫面呈現，表頭保持列表選取狀態。
    @IBAction private func modeChanged(_ sender: UISegmentedControl) {
        guard sender.selectedSegmentIndex == 1 else { return }
        sender.selectedSegmentIndex = 0
        self.endEditing(true)
        self.delegate?.onMapAction()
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
