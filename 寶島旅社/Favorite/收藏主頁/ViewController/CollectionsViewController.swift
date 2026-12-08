import UIKit

final class CollectionsViewController: HMBaseViewController {
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var emptyLabel: UILabel!

    @IBOutlet private weak var summaryLabel: UILabel!
    @IBOutlet private weak var segmentedControl: UISegmentedControl!
    @IBOutlet private weak var fixedHeaderStack: UIStackView!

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

    /// 地圖以獨立畫面呈現，摘要列保持列表選取狀態。
    @IBAction private func modeChanged(_ sender: UISegmentedControl) {
        guard sender.selectedSegmentIndex == 1 else { return }
        sender.selectedSegmentIndex = 0
        self.view.endEditing(true)
        self.onMapAction()
    }

    /// 切換區段收合狀態。
    @objc private func sectionTapped(_ sender: UIButton) {
        self.viewModel.toggleSection(sender.tag)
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
        guard section == 0 else {
            return self.makeRegionHeader(section: section - 1)
        }
        
        let header = self.headerView ?? HMCollectionsHeaderView()
        header.delegate = self
        header.configure(filters: self.viewModel.filterOptions,
                         isGrouped: self.viewModel.isGrouped, sort: self.viewModel.sort)
        self.headerView = header
        return header
    }

    /// 建立地區收合標題，section 對應 ViewModel 的地區索引。
    private func makeRegionHeader(section: Int) -> UIView? {
        guard self.viewModel.isGrouped else {
            return nil
        }
        
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.plain()
        configuration.title = self.viewModel.titleForSection(section)
        configuration.image = UIImage(systemName: self.viewModel.isSectionCollapsed(section) ? "chevron.right" : "chevron.down")

        configuration.imagePadding = 8
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20)

        button.configuration = configuration
        button.contentHorizontalAlignment = .leading
        button.tag = section
        button.accessibilityValue = self.viewModel.isSectionCollapsed(section) ? "已收合" : "已展開"
        button.addTarget(self, action: #selector(self.sectionTapped(_:)), for: .touchUpInside)
        button.backgroundColor = .clear
        button.tintColor = .orange

        return button
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        if section == 0 { return UITableView.automaticDimension }
        return self.viewModel.isGrouped ? max(44, UIFont.preferredFont(forTextStyle: .body).lineHeight + 24) : .leastNormalMagnitude
    }
}

// MARK: - 更新與互動
extension CollectionsViewController: CollectionsViewModelDelegate {

    /// 同步數量、膠囊與空畫面。
    func reloadData() {
        self.setupHeaderView()
        self.emptyLabel.text = self.viewModel.emptyMessage
        self.emptyLabel.isHidden = !self.viewModel.visibleItems.isEmpty
        self.summaryLabel.text = self.viewModel.summary
        self.headerView?.configure(filters: self.viewModel.filterOptions,
                                   isGrouped: self.viewModel.isGrouped, sort: self.viewModel.sort)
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
        self.collectionsFlowController.start(hotels: self.viewModel.visibleHotels, from: self)
    }

    /// 更新膠囊條件。
    func onFilterAction(_ filter: HMCollectionFilter) {
        self.viewModel.setFilter(filter)
    }

    /// 更新分組偏好。
    func onGroupingAction(_ isGrouped: Bool) {
        self.viewModel.setGrouped(isGrouped)
    }

    /// 更新排序。
    func onSortAction(_ sort: HMCollectionSort) {
        self.viewModel.setSort(sort)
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
