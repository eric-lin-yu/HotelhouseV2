//
//  HMExploreViewController.swift
//  寶島旅社
//
//  Created by Eric Lin. on 2022/10/12.
//

import UIKit
import CoreLocation
import MessageUI
import SkeletonView

class HMExploreViewController: HMBaseViewController {
    private let hotelFlowController = HMHotelFlowController()
    @IBOutlet weak var tableView: UITableView!
    
    @IBOutlet private weak var showSearchButton: UIButton!
    
    @IBOutlet private weak var searchContainer: UIView!
    @IBOutlet private weak var emptyLabel: UILabel!
    private var searchController: HMExploreSearchViewController?
    private var viewModel: HMExploreViewModel

    init(viewModel: HMExploreViewModel) {
        self.viewModel = viewModel
        super.init(nibName: HMExploreViewController.className, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.viewModel.delegate = self
        
        self.setupSearchView()
        self.tableView.isSkeletonable = true
        self.setBackgroundTheme(.saWhite)
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 列表延伸至玻璃下方；起始內容仍避開按鈕，捲動時可穿過背景。
        let topInset = max(0, self.showSearchButton.frame.maxY + 8 - self.view.safeAreaInsets.top)
        if self.tableView.contentInset.top != topInset {
            self.tableView.contentInset.top = topInset
            self.tableView.verticalScrollIndicatorInsets.top = topInset
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        
        viewModel.fetchDataIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }
}

// MARK: - Private
extension HMExploreViewController {
    
    /// 首次進入嵌入正式搜尋頁；結果頁沿用現有列表。
    private func setupSearchView() {
        self.configureSearchButton()
        guard !self.viewModel.hasSearched else {
            self.searchContainer.isHidden = true
            return
        }
        let controller = self.makeSearchController()
        self.searchController = controller
        self.addChild(controller)
        controller.view.frame = self.searchContainer.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.searchContainer.addSubview(controller.view)
        controller.didMove(toParent: self)
        self.showSearchButton.isHidden = true
        self.tableView.isHidden = true
    }

    /// 每次建立獨立草稿；取消 sheet 不會修改結果頁的條件。
    private func makeSearchController() -> HMExploreSearchViewController {
        let model = HMExploreSearchViewModel(criteria: self.viewModel.searchCriteria,
                                             defaults: .standard, locationManager: CLLocationManager(),
                                             radius: HMMapPreferences.shared.radius)
        let controller = HMExploreSearchViewController(viewModel: model)
        controller.delegate = self
        return controller
    }

    /// 使用摘要按鈕重新搜尋；篩選膠囊於下一階段整合。
    private func configureSearchButton() {
        var configuration = self.showSearchButton.configuration
        configuration?.title = self.viewModel.hasSearched
            ? "\(self.viewModel.searchSummary)　\(self.viewModel.numberOfRows) 間 ›" : "搜尋旅宿"
        self.showSearchButton.configuration = configuration
        self.showSearchButton.accessibilityLabel = configuration?.title
        self.showSearchButton.accessibilityHint = "開啟旅宿搜尋畫面"
    }

    /// 開啟可取消的重新搜尋 sheet。
    @IBAction private func toggleSearchViewVisibility() {
        guard self.presentedViewController == nil else { return }
        let controller = self.makeSearchController()
        controller.modalPresentationStyle = .pageSheet
        controller.sheetPresentationController?.detents = [.large()]
        controller.sheetPresentationController?.prefersGrabberVisible = true
        self.present(controller, animated: true)
    }
}

//MARK: - TableView
// SkeletonTableViewDataSource change UITableViewDataSource
extension HMExploreViewController: SkeletonTableViewDataSource, UITableViewDelegate {
    // skeletonView
    func collectionSkeletonView(_ skeletonView: UITableView, cellIdentifierForRowAt indexPath: IndexPath) -> ReusableCellIdentifier {
        return skeletonView.registerCellAutoIdentifier(HMExploreTableViewCell.self)
    }
    
    // show skeletonView
    func collectionSkeletonView(_ skeletonView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 2
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return self.viewModel.numberOfRows
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.cellAutoIdentifier(HMExploreTableViewCell.self, indexPath: indexPath) as! HMExploreTableViewCell
        
        let hotel = viewModel.hotel(at: indexPath.row)
        cell.configure(with: hotel)
        cell.delegate = self
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        let hotel = self.viewModel.filteredHotels[indexPath.row]
        self.hotelFlowController.start(entrance: .details(hotel), from: self)
    }
}

// MARK: - HMExploreViewModelDelegate
extension HMExploreViewController: HMExploreViewModelDelegate {

    func reloadData() {
        self.tableView.reloadData()
        self.configureSearchButton()
        self.emptyLabel.text = self.viewModel.isLoading ? "正在載入旅宿資料…"
            : (self.viewModel.loadErrorMessage ?? "沒有符合條件的旅宿，請重新搜尋")
        self.emptyLabel.isHidden = !self.viewModel.hasSearched || self.viewModel.numberOfRows > 0
    }

    func viewModelDidFail(_ error: Error) {
        DispatchQueue.main.async {
            LoadingPageView.shard.dismiss()
            self.view.showToast(text: "資料讀取失敗")
            #if DEBUG
            print(error)
            #endif
        }
    }
    
    func presentUpdateSuggestion(serverTime: String) {
        let message = "偵測到政府平臺有新的旅宿資料（\(serverTime)）\n是否前往「關於」頁面更新離線資料庫？"
        HMCommonAlertManager.showAlert(title: "更新提醒",
                                       message: message,
                                       primaryButtonTitle: "前往更新",
                                       secondaryButtonTitle: "取消",
                                       primaryButtonAction: {
            self.tabBarController?.selectedIndex = 3
        })
    }
}

//MARK: - HMExploreTableViewCellDelegate
extension HMExploreViewController: HMExploreTableViewCellDelegate {

    /// 撥打電話。
    func cellDidTapPhone(_ hotel: Hotel) {
        self.callPhoneOnBase(name: hotel.name, phoneNumber: hotel.tel)
    }
    
    func cellDidTapWebsite(_ hotel: Hotel) {
        self.hotelFlowController.start(entrance: .website(hotel), from: self)
    }

    /// 收藏異動提交成功後更新按鈕；取消收藏先經共同確認流程。
    func cellDidTapFavorite(_ hotel: Hotel) {
        HMCollectionsFlowController.requestFavoriteChange(hotel, realmManager: RealmManager.shard) { [weak self] in
            self?.tableView.reloadData()
        }
    }
}

// MARK: - 搜尋入口
extension HMExploreViewController: HMExploreSearchViewControllerDelegate {
    /// 接受已提交的條件；零結果仍回到結果頁，取消 sheet 則不會呼叫此方法。
    func onSearchAction(_ controller: HMExploreSearchViewController, criteria: HMExploreSearchCriteria) {
        self.viewModel.setSearchCriteria(criteria)
        if self.viewModel.loadErrorMessage != nil { self.viewModel.fetchDataIfNeeded() }
        if controller.parent === self {
            controller.willMove(toParent: nil)
            controller.view.removeFromSuperview()
            controller.removeFromParent()
            self.searchController = nil
        } else {
            controller.dismiss(animated: true)
        }
        self.searchContainer.isHidden = true
        self.showSearchButton.isHidden = false
        self.tableView.isHidden = false
        self.view.layoutIfNeeded()
        self.tableView.setContentOffset(CGPoint(x: 0, y: -self.tableView.adjustedContentInset.top), animated: false)
    }
}
