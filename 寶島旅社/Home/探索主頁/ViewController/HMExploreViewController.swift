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
    
    private var headerView: HMExploreHeaderView?
    
    @IBOutlet private weak var searchContainer: UIView!
    @IBOutlet private weak var emptyLabel: UILabel!
    @IBOutlet private weak var clearFiltersButton: UIButton!
    private var searchController: HMExploreSearchViewController?
    private var viewModel: HMExploreViewModel
    private let locationManager: CLLocationManager

    init(viewModel: HMExploreViewModel, locationManager: CLLocationManager = CLLocationManager()) {
        self.locationManager = locationManager
        self.viewModel = viewModel
        super.init(nibName: HMExploreViewController.className, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.viewModel.delegate = self
        self.locationManager.delegate = self
        self.locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        
        self.setupSearchView()
        self.tableView.isSkeletonable = true
        self.tableView.backgroundColor = .saWhiteBackground
        self.tableView.sectionHeaderTopPadding = 0
        self.setBackgroundTheme(.saWhite)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        self.refreshLocation()
        self.viewModel.fetchDataIfNeeded()
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        self.restoreExplorationChrome()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        self.restoreExplorationChrome()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }
}

// MARK: - Private
extension HMExploreViewController {
    /// 返回時立即同步導覽列與 section header 排版，包含互動式返回完成或取消。
    private func restoreExplorationChrome() {
        guard let navigation = self.navigationController,
              navigation.topViewController === self else { return }
        navigation.setNavigationBarHidden(true, animated: false)
        navigation.view.setNeedsLayout()
        navigation.view.layoutIfNeeded()
        self.view.setNeedsLayout()
        self.view.layoutIfNeeded()
        self.tableView.setNeedsLayout()
        self.tableView.layoutIfNeeded()
    }

    /// 首次進入嵌入正式搜尋頁；結果頁沿用現有列表。
    private func setupSearchView() {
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

    /// 開啟可取消的重新搜尋 sheet。
    private func presentSearch() {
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
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard self.viewModel.hasSearched else { return nil }
        let header = self.headerView ?? HMExploreHeaderView()
        header.delegate = self
        header.configure(filters: self.viewModel.filterOptions)
        self.headerView = header
        return header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return self.viewModel.hasSearched ? UITableView.automaticDimension : .leastNormalMagnitude
    }

    func tableView(_ tableView: UITableView, estimatedHeightForHeaderInSection section: Int) -> CGFloat {
        return self.viewModel.hasSearched ? 120 : .leastNormalMagnitude
    }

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
        cell.configure(with: hotel, isFavorite: self.viewModel.isHotelSaved(hotel))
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
        // 類型選單開啟時只更新列，保留表頭與選單錨點，讓使用者能連續勾選。
        if self.headerView?.isTypeMenuVisible == true {
            let oldCount = self.tableView.numberOfRows(inSection: 0)
            let newCount = self.viewModel.numberOfRows
            self.headerView?.configure(filters: self.viewModel.filterOptions)
            UIView.performWithoutAnimation {
                self.tableView.performBatchUpdates {
                    let commonCount = min(oldCount, newCount)
                    self.tableView.reloadRows(at: (0..<commonCount).map { IndexPath(row: $0, section: 0) }, with: .none)
                    if oldCount > newCount {
                        self.tableView.deleteRows(at: (newCount..<oldCount).map { IndexPath(row: $0, section: 0) }, with: .none)
                    } else if newCount > oldCount {
                        self.tableView.insertRows(at: (oldCount..<newCount).map { IndexPath(row: $0, section: 0) }, with: .none)
                    }
                }
            }
        } else {
            self.tableView.reloadData()
        }
        self.emptyLabel.text = self.viewModel.isLoading ? "正在載入旅宿資料…"
            : (self.viewModel.loadErrorMessage ?? "沒有符合條件的旅宿，請重新搜尋")
        self.emptyLabel.isHidden = !self.viewModel.hasSearched || self.viewModel.numberOfRows > 0
        self.clearFiltersButton.isHidden = self.emptyLabel.isHidden || self.viewModel.isLoading
            || self.viewModel.loadErrorMessage != nil || (self.viewModel.searchCriteria?.filters.activeCount ?? 0) == 0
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
    /// 卡片位置按鈕沿用共用旅宿地圖流程。
    func onLocationAction(_ hotel: Hotel) {
        self.hotelFlowController.start(entrance: .location(hotel), from: self)
    }

    /// 卡片詳細資料按鈕沿用共用旅宿明細流程。
    func onDetailsAction(_ hotel: Hotel) {
        self.hotelFlowController.start(entrance: .details(hotel), from: self)
    }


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
            self?.viewModel.setSavedHotelsChanged()
        }
    }
}

// MARK: - 搜尋入口
extension HMExploreViewController: HMExploreSearchViewControllerDelegate {
    /// 接受已提交的條件；零結果仍回到結果頁，取消 sheet 則不會呼叫此方法。
    func onSearchAction(_ controller: HMExploreSearchViewController, criteria: HMExploreSearchCriteria) {
        let didClearFilters = self.viewModel.setSearchCriteria(criteria)
        if self.viewModel.loadErrorMessage != nil { self.viewModel.fetchDataIfNeeded() }
        if controller.parent === self {
            controller.willMove(toParent: nil)
            controller.view.removeFromSuperview()
            controller.removeFromParent()
            self.searchController = nil
        } else {
            controller.dismiss(animated: true) { [weak self] in
                if didClearFilters { self?.view.showToast(text: "已清除篩選") }
            }
        }
        self.searchContainer.isHidden = true
        self.tableView.isHidden = false
        self.view.layoutIfNeeded()
        self.tableView.setContentOffset(CGPoint(x: 0, y: -self.tableView.adjustedContentInset.top), animated: false)
    }
}

// MARK: - HMExploreHeaderViewDelegate
extension HMExploreViewController: HMExploreHeaderViewDelegate {
    /// 點擊搜尋摘要時開啟搜尋條件草稿。
    func onSearchAction() {
        self.presentSearch()
    }

    /// 套用篩選或排序並回到結果列表起點。
    func onFilterAction(_ action: HMExploreFilterAction) {
        switch action {
        case .showFilters:
            guard self.presentedViewController == nil else { return }
            let controller = HMExploreFilterViewController(viewModel: self.viewModel.makeFilterViewModel())
            controller.delegate = self
            controller.modalPresentationStyle = .pageSheet
            controller.sheetPresentationController?.detents = [.large()]
            controller.sheetPresentationController?.prefersGrabberVisible = true
            self.present(controller, animated: true)
            return
        case .price, .type, .clear:
            self.viewModel.setQuickFilter(action)
        case .sort(let sort):
            self.viewModel.setSort(sort)
            if sort == .nearest { self.refreshLocation() }
        }
        self.tableView.setContentOffset(CGPoint(x: 0, y: -self.tableView.adjustedContentInset.top), animated: false)
    }
}

// MARK: - 篩選提交
extension HMExploreViewController: HMExploreFilterViewControllerDelegate {
    /// 接受草稿後重新顯示結果，取消 sheet 不會觸發此方法。
    func onApplyFiltersAction(_ controller: HMExploreFilterViewController, filters: HMExploreFilterState) {
        self.viewModel.setFilters(filters)
        controller.dismiss(animated: true)
        self.tableView.setContentOffset(CGPoint(x: 0, y: -self.tableView.adjustedContentInset.top), animated: false)
    }
}

// MARK: - 距離排序
extension HMExploreViewController: CLLocationManagerDelegate {
    /// 只在已有授權時取得位置，不為排序主動要求授權。
    private func refreshLocation() {
        let status = self.locationManager.authorizationStatus
        let authorized = status == .authorizedAlways || status == .authorizedWhenInUse
        let location = self.locationManager.location.flatMap { location -> CLLocation? in
            guard location.horizontalAccuracy >= 0, abs(location.timestamp.timeIntervalSinceNow) < 300 else { return nil }
            return location
        }
        self.viewModel.setLocation(location, authorized: authorized)
        if authorized { self.locationManager.requestLocation() }
    }

    /// 包含從設定返回後的授權變更；撤銷時立即退回推薦排序。
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard self.isViewLoaded else { return }
        self.refreshLocation()
    }

    /// 更新有效位置並重算距離排序。
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let status = manager.authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse,
              let location = locations.last, location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 300,
              CLLocationCoordinate2DIsValid(location.coordinate) else { return }
        self.viewModel.setLocation(location, authorized: true)
    }

    /// 定位失敗且無有效位置時回到推薦，避免呈現無意義的距離排序。
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard self.viewModel.currentLocation == nil, self.viewModel.searchCriteria?.sort == .nearest else { return }
        self.viewModel.setSort(.recommended)
        self.view.showToast(text: "無法取得目前位置，已改為推薦排序")
    }
}

extension HMExploreViewController {
    /// 空結果提供直接復原篩選的入口，保留搜尋範圍與排序。
    @IBAction private func clearFiltersTapped() {
        self.onFilterAction(.clear)
    }
}
