import UIKit

final class CollectionsViewController: HMBaseViewController {
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var emptyLabel: UILabel!

    @IBOutlet private weak var summaryLabel: UILabel!
    @IBOutlet private weak var segmentedControl: UISegmentedControl!
    @IBOutlet private weak var fixedHeaderStack: UIStackView!

    @IBOutlet private weak var actionContainer: HMActionBarView!

    private let hotelFlowController = HMHotelFlowController()
    private let collectionsFlowController = HMCollectionsFlowController()
    private var headerView: HMCollectionsHeaderView?
    private let viewModel: CollectionsViewModel

    init(viewModel: CollectionsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: CollectionsViewController.className, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.enableTapToDismissKeyboardOnBase()
        self.setBackgroundTheme(.saWhite)

        self.fixedHeaderStack.isHidden = true
        self.fixedHeaderStack.arrangedSubviews.forEach { $0.isHidden = true }
        self.summaryLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.summaryLabel.adjustsFontForContentSizeCategory = true
        self.summaryLabel.textColor = .secondaryLabel
        self.segmentedControl.accessibilityLabel = "收藏顯示模式"
        self.tableView.keyboardDismissMode = .onDrag
        self.setupSideControls()
        self.viewModel.delegate = self
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        self.viewModel.loadHotels()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    /// 無收藏時隱藏摘要並釋放搜尋表頭，搜尋零結果時仍保留輸入。
    private func setupHeaderView() {
        self.fixedHeaderStack.isHidden = self.viewModel.items.isEmpty
        self.fixedHeaderStack.arrangedSubviews.forEach { $0.isHidden = self.viewModel.items.isEmpty }
        if self.viewModel.items.isEmpty {
            self.headerView = nil
        }
    }

    /// 配置共用操作列，頁面僅管理項目與操作結果。
    private func setupSideControls() {
        self.actionContainer.delegate = self
        self.updateSortMenu()
    }

    /// 將排序狀態轉為操作列的顯示資料。
    private func updateSortMenu() {
        let menuItems = HMCollectionSort.allCases.enumerated().map { index, sort in
            HMActionBarMenuItem(id: String(index), title: sort.title, isSelected: sort == self.viewModel.sort)
        }
        
        self.actionContainer.configure(with: self.viewModel.items.isEmpty ? [] : [
            HMActionBarItem(action: .sort, image: UIImage(named: "ic_sort")?.withRenderingMode(.alwaysTemplate), title: "收藏排序",
                            accessibilityValue: self.viewModel.sort.title, menuItems: menuItems),
            HMActionBarItem(action: .scrollToTop, image: UIImage(named: "ic_arrow-up-to-line")?.withRenderingMode(.alwaysTemplate), title: "回到最上方")
        ])
    }

    /// 地圖以獨立畫面呈現，摘要列保持列表選取狀態。
    @IBAction private func modeChanged(_ sender: UISegmentedControl) {
        guard sender.selectedSegmentIndex == 1 else { return }
        sender.selectedSegmentIndex = 0
        self.view.endEditing(true)
        self.onMapAction()
    }

}

// MARK: - 資料來源
extension CollectionsViewController: UITableViewDataSource, UITableViewDelegate {

    func numberOfSections(in tableView: UITableView) -> Int {
        self.viewModel.numberOfTableSections()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        self.viewModel.numberOfTableRows(in: section)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let rowModel = self.viewModel.rowModelAtIndexPath(indexPath),
              let cellType = HMCollectionsViewModelCellType(rawValue: rowModel.cellType) else {
            return UITableViewCell()
        }
        switch cellType {
        case .collection:
            let cell = tableView.cellAutoIdentifier(CollectionsTableViewCell.self, indexPath: indexPath) as! CollectionsTableViewCell
            if let cellModel = rowModel.cellModel as? CollectionsTableViewCellModel {
                cell.configure(with: cellModel)
            }
            cell.delegate = self
            return cell
        }
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = self.headerView ?? HMCollectionsHeaderView()
        header.delegate = self
        header.configure(filters: self.viewModel.filterOptions)
        self.headerView = header
        return header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        UITableView.automaticDimension
    }
}

// MARK: - 更新與互動
extension CollectionsViewController: CollectionsViewModelDelegate {

    /// 同步數量、膠囊與空畫面。
    func reloadData() {
        self.setupHeaderView()
        self.updateSortMenu()
        self.actionContainer.isHidden = self.viewModel.items.isEmpty
        self.emptyLabel.text = self.viewModel.emptyMessage
        self.emptyLabel.isHidden = !self.viewModel.visibleItems.isEmpty
        self.summaryLabel.text = self.viewModel.summary
        self.headerView?.configure(filters: self.viewModel.filterOptions)
        self.view.setNeedsLayout()
        self.tableView.reloadData()
    }

    /// 顯示讀取錯誤。
    func viewModelDidFail() {
        HMCommonAlertManager.showError(title: "無法讀取收藏", message: "請稍後再試。")
    }
}

// MARK: - HeaderView 事件
extension CollectionsViewController: HMCollectionsHeaderViewDelegate {

    /// 將搜尋字交由 ViewModel 篩選。
    func onSearchAction(_ keyword: String) {
        self.viewModel.search(keyword: keyword)
    }

    /// 開啟目前篩選結果的收藏地圖。
    func onMapAction() {
        guard !self.viewModel.visibleHotels.isEmpty else {
            self.view.showToast(text: "目前沒有符合條件的收藏")
            return
        }
        self.collectionsFlowController.start(collections: self.viewModel, from: self)
    }

    /// 更新膠囊條件。
    func onFilterAction(_ filter: HMCollectionFilter) {
        self.viewModel.setFilter(filter)
    }

    /// 字級變更時重新計算表頭與資料列尺寸。
    func onHeaderLayoutAction() {
        self.view.setNeedsLayout()
        self.tableView.reloadData()
    }
}

// MARK: - CollectionsTableViewCellDelegate
extension CollectionsViewController: CollectionsTableViewCellDelegate {
    /// 點擊新增筆記。
    func onEditNoteAction(hotel: Hotel) {
        self.collectionsFlowController.startNote(hotel: hotel, realmManager: RealmManager.shard, from: self)
    }

    /// 點擊詳細資訊。
    func onDetailsAction(hotel: Hotel) {
        self.hotelFlowController.start(entrance: .details(hotel), from: self)
    }

    /// 點擊刪除。
    func onDeleteAction(hotel: Hotel) {
        HMCollectionsFlowController.requestFavoriteChange(hotel, realmManager: RealmManager.shard,
                                                        removeOnly: true) { [weak self] in
            self?.viewModel.loadHotels()
        }
    }
}

// MARK: - HMActionBarViewDelegate
extension CollectionsViewController: HMActionBarViewDelegate {
    /// 處理操作列回頂端事件。
    func onActionBarAction(_ actionBar: HMActionBarView, action: HMActionBarAction, sourceView: UIView) {
        guard action == .scrollToTop else { return }
        self.view.endEditing(true)
        self.tableView.setContentOffset(CGPoint(x: 0, y: -self.tableView.adjustedContentInset.top), animated: true)
    }

    /// 將選單識別轉回本頁排序規則。
    func onActionBarMenuAction(_ actionBar: HMActionBarView, action: HMActionBarAction, itemID: String) {
        guard action == .sort, let index = Int(itemID), HMCollectionSort.allCases.indices.contains(index) else { return }
        self.viewModel.setSort(HMCollectionSort.allCases[index])
    }
}
