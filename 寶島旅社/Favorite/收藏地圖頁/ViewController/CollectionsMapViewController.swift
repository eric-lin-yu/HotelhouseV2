//
//  CollectionsMapViewController.swift
//  寶島旅社
//
//  Created by Eric Lin on 2025/12/31.
//  Copyright © 2025 Eric Lin. All rights reserved.
//

import UIKit
import MapKit

final class CollectionsMapViewController: HMBaseViewController {
    weak var flowDelegate: (any HMFlowControllerDelegate)?
    
    @IBOutlet private weak var mapView: MKMapView!
    @IBOutlet private weak var collectionView: UICollectionView!
    @IBOutlet private weak var filtersView: HMCollectionFilterView!
    @IBOutlet private weak var closeButton: UIButton!
    @IBOutlet private weak var actionBar: HMActionBarView!
    @IBOutlet private weak var positionLabel: UILabel!
    @IBOutlet private weak var emptyLabel: UILabel!
    
    private let viewModel: CollectionsMapViewModel
    private let locationManager = CLLocationManager()
    private var locationTimeout: Task<Void, Never>?
    private var shouldCenterLocation = false
    private var isScrollingFromPin = false
    private var didShowInitialRegion = false
    private var cardWidth: CGFloat = 0
    private var dragStartIndex = 0

    init(viewModel: CollectionsMapViewModel) {
        self.viewModel = viewModel
        super.init(nibName: CollectionsMapViewController.className, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    deinit { self.locationTimeout?.cancel() }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.filtersView.delegate = self
        self.actionBar.delegate = self
        self.viewModel.delegate = self
        self.locationManager.delegate = self
        self.locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        self.mapView.showsUserLocation = true
        self.mapView.pointOfInterestFilter = MKPointOfInterestFilter(including: [.publicTransport, .parking])
        self.mapView.register(HMCollectionAnnotationView.self, forAnnotationViewWithReuseIdentifier: "favorite")
        self.collectionView.decelerationRate = .fast
        self.collectionView.contentInsetAdjustmentBehavior = .never
        var close: UIButton.Configuration
        if #available(iOS 26.0, *) { close = .glass() } else { close = .gray() }
        close.image = UIImage(systemName: "xmark")
        close.imagePadding = 6
        close.cornerStyle = .capsule
        close.baseForegroundColor = .label
        self.closeButton.configuration = close
        
        self.positionLabel.backgroundColor = .clear
        self.positionLabel.layer.cornerRadius = 12
        self.positionLabel.clipsToBounds = true
        self.configureActions()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        self.viewModel.activate()
        if self.didShowInitialRegion { self.focusOnSelection(animated: false) }
        self.refreshLocationAuthorization()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // 地圖本身隱藏導覽列，離頁時還原，讓筆記與詳細頁顯示原生返回按鈕。
        self.navigationController?.setNavigationBarHidden(false, animated: animated)
        self.locationManager.stopUpdatingLocation()
        self.locationTimeout?.cancel()
        self.shouldCenterLocation = false
        self.viewModel.deactivate()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = max(1, self.collectionView.bounds.width - 48)
        if self.cardWidth != width, let layout = self.collectionView.collectionViewLayout as? UICollectionViewFlowLayout {
            self.cardWidth = width
            layout.itemSize = CGSize(width: width, height: self.collectionView.bounds.height)
            layout.minimumLineSpacing = 12
            layout.sectionInset = UIEdgeInsets(top: 0, left: 24, bottom: 0, right: 24)
            layout.invalidateLayout()
            self.scrollToSelection(animated: false)
        }
    }

    /// 關閉此流程；保留列表篩選與筆記異動。
    @IBAction private func closeTapped() {
        self.flowDelegate?.nextWithRequestData(requestData: [HMCollectionsMapEntrance.description: HMCollectionsMapEntrance.close], vcClass: CollectionsMapViewController.self)
    }

    /// 配置圖層選單與共用工具列。
    private func configureActions() {
        self.actionBar.configure(with: [
            HMActionBarItem(action: .userLocation, symbol: "location.viewfinder", title: "我的位置"),
            HMActionBarItem(action: .custom("fit"), symbol: "arrow.up.left.and.arrow.down.right", title: "顯示全部收藏", isEnabled: !self.viewModel.annotations.isEmpty),
            HMActionBarItem(action: .custom("layers"), symbol: "square.3.layers.3d", title: "圖層", menuItems: [
                HMActionBarMenuItem(id: "standard", title: "標準", isSelected: self.mapView.mapType == .standard),
                HMActionBarMenuItem(id: "hybrid", title: "混合", isSelected: self.mapView.mapType == .hybrid)
            ])
        ])
    }

    /// 以目前篩選結果縮放，不將已排除旅宿重新加入地圖。
    private func showAllAnnotations() {
        guard !self.viewModel.annotations.isEmpty else { return }
        self.mapView.showAnnotations(self.viewModel.annotations, animated: true)
    }

    /// 卡片選取改變時才移動地圖；MapKit 選取回呼以旗標隔離。
    private func selectCard(at index: Int) {
        guard let model = self.viewModel.model(at: index), let hotel = model.hotel,
              self.viewModel.setSelectedID(hotel.id) else { return }
        self.focusOnSelection()
        self.updateSelectionUI()
    }

    /// 對準選中旅宿並顯示其評分與筆記狀態。
    private func focusOnSelection(animated: Bool = true) {
        guard let pin = self.viewModel.annotations.first(where: { $0.hotelID == self.viewModel.selectedID }) else { return }
        self.mapView.setRegion(MKCoordinateRegion(center: pin.coordinate, latitudinalMeters: 1200, longitudinalMeters: 1200), animated: animated)
        self.updateSelectionUI()
    }

    /// 捲動來源為大頭針時，不反向移動地圖。
    private func scrollToSelection(animated: Bool) {
        guard let index = self.viewModel.selectedIndex(), self.collectionView.numberOfItems(inSection: 0) > index else { return }
        self.isScrollingFromPin = animated
        self.collectionView.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: animated)
    }

    /// 更新位置指示與可見針；封面照片只在街區尺度使用。
    private func updateSelectionUI() {
        let count = self.viewModel.models.count
        self.positionLabel.text = "\(self.viewModel.selectedIndex().map { $0 + 1 } ?? 0) / \(count)"
        let showsPhoto = self.mapView.region.span.latitudeDelta < 0.015
        for pin in self.viewModel.annotations {
            guard let view = self.mapView.view(for: pin) as? HMCollectionAnnotationView,
                  let model = self.viewModel.models.first(where: { $0.hotel?.id == pin.hotelID }) else { continue }
            view.configure(with: model, selected: pin.hotelID == self.viewModel.selectedID, showsPhoto: showsPhoto)
        }
    }

    /// 非減速拖曳與減速結束共用同一個置中索引判斷。
    private func finishCardScroll() {
        guard !self.isScrollingFromPin else { return }
        guard let index = self.centeredCardIndex() else { return }
        self.selectCard(at: index)
    }

    /// 以實際 layout 中心取得最近卡片，避免間距或 inset 導致找不到列。
    private func centeredCardIndex() -> Int? {
        let center = self.collectionView.contentOffset.x + self.collectionView.bounds.width / 2
        return (0..<self.collectionView.numberOfItems(inSection: 0)).min { left, right in
            let lhs = self.collectionView.layoutAttributesForItem(at: IndexPath(item: left, section: 0))?.center.x ?? .greatestFiniteMagnitude
            let rhs = self.collectionView.layoutAttributesForItem(at: IndexPath(item: right, section: 0))?.center.x ?? .greatestFiniteMagnitude
            return abs(lhs - center) < abs(rhs - center)
        }
    }

    /// 未授權不顯示舊距離；只有工具列點擊才主動要求權限。
    private func refreshLocationAuthorization() {
        let status = self.locationManager.authorizationStatus
        if status == .authorizedAlways || status == .authorizedWhenInUse {
            self.locationManager.requestLocation()
        } else {
            self.viewModel.setLocation(nil)
        }
    }
}

// MARK: - 資料更新與篩選
extension CollectionsMapViewController: HMCollectionsMapViewModelDelegate, HMCollectionFilterViewDelegate {
    
    /// 筆記與篩選同步刷新卡片、標記，保留有效選取。
    func didUpdateCollections() {
        guard self.isViewLoaded else { return }
        self.isScrollingFromPin = false
        self.filtersView.configure(options: self.viewModel.collections.filterOptions)
        self.collectionView.reloadData()
        self.collectionView.layoutIfNeeded()
        self.emptyLabel.text = self.viewModel.collections.emptyMessage
        self.emptyLabel.isHidden = !self.viewModel.models.isEmpty
        self.collectionView.isHidden = self.viewModel.models.isEmpty
        let wanted = Set(self.viewModel.annotations.map(\.hotelID))
        let existing = self.mapView.annotations.compactMap { $0 as? HMCollectionMapAnnotation }
        self.mapView.removeAnnotations(existing.filter { !wanted.contains($0.hotelID) })
        let ids = Set(existing.map(\.hotelID))
        self.mapView.addAnnotations(self.viewModel.annotations.filter { !ids.contains($0.hotelID) })
        self.scrollToSelection(animated: false)
        self.updateSelectionUI()
        self.configureActions()
        if !self.didShowInitialRegion, !self.viewModel.annotations.isEmpty {
            self.didShowInitialRegion = true
            self.focusOnSelection()
        }
    }
    /// 定位只更新可見卡片距離，不重載、不移動目前卡片。
    func didUpdateDistances() {
        for indexPath in self.collectionView.indexPathsForVisibleItems {
            guard let cell = self.collectionView.cellForItem(at: indexPath) as? HotelMapCollectionViewCell,
                  let model = self.viewModel.model(at: indexPath.item) else { continue }
            cell.updateDistance(model.distanceText)
        }
    }

    func didFailWithError() {
        HMCommonAlertManager.showError(title: "無法讀取收藏", message: "請稍後再試。")
    }
    func onFilterAction(_ filter: HMCollectionFilter) {
        self.viewModel.collections.setFilter(filter)
        self.showAllAnnotations()
    }
}

// MARK: - 地圖與卡片同步
extension CollectionsMapViewController: MKMapViewDelegate, UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { self.viewModel.models.count }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.cellAutoIdentifier(HotelMapCollectionViewCell.self, indexPath: indexPath) as! HotelMapCollectionViewCell
        if let model = self.viewModel.model(at: indexPath.item) { cell.configure(with: model) }
        cell.delegate = self
        return cell
    }
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        self.isScrollingFromPin = false
        self.dragStartIndex = self.centeredCardIndex() ?? 0
    }
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { self.finishCardScroll() }
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { self.finishCardScroll() }
    }
    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { self.isScrollingFromPin = false }
    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        guard !self.viewModel.models.isEmpty else { return }
        let step = self.cardWidth + 12
        let projected = Int((targetContentOffset.pointee.x / max(1, step)).rounded())
        let index = max(0, min(self.viewModel.models.count - 1,
            max(self.dragStartIndex - 1, min(self.dragStartIndex + 1, projected))))
        guard let attributes = self.collectionView.layoutAttributesForItem(at: IndexPath(item: index, section: 0)) else { return }
        targetContentOffset.pointee.x = attributes.center.x - self.collectionView.bounds.width / 2
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
        if let cluster = annotation as? MKClusterAnnotation {
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "cluster") as? MKMarkerAnnotationView ?? MKMarkerAnnotationView(annotation: cluster, reuseIdentifier: "cluster")
            view.annotation = cluster
            view.glyphText = "\(cluster.memberAnnotations.count)"
            view.markerTintColor = .sageGreen
            view.canShowCallout = false
            view.accessibilityLabel = "\(cluster.memberAnnotations.count) 間收藏旅宿，點擊展開"
            return view
        }
        guard let pin = annotation as? HMCollectionMapAnnotation,
              let model = self.viewModel.models.first(where: { $0.hotel?.id == pin.hotelID }) else { return nil }
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: "favorite", for: pin) as! HMCollectionAnnotationView
        view.configure(with: model, selected: pin.hotelID == self.viewModel.selectedID, showsPhoto: mapView.region.span.latitudeDelta < 0.015)
        return view
    }
    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        if let cluster = view.annotation as? MKClusterAnnotation {
            self.mapView.showAnnotations(cluster.memberAnnotations, animated: true)
            return
        }
        guard self.navigationController?.topViewController === self, let pin = view.annotation as? HMCollectionMapAnnotation,
              self.viewModel.setSelectedID(pin.hotelID) else { return }
        self.scrollToSelection(animated: true)
        self.updateSelectionUI()
    }
    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) { self.updateSelectionUI() }
}

// MARK: - 工具列與定位
extension CollectionsMapViewController: HMActionBarViewDelegate, CLLocationManagerDelegate {
    func onActionBarAction(_ actionBar: HMActionBarView, action: HMActionBarAction, sourceView: UIView) {
        switch action {
        case .userLocation:
            HMPermissionHelper.automaticallyPermissionAuthorized(kind: .location) { [weak self] authorized in
                guard let self, self.viewIfLoaded?.window != nil, self.navigationController?.topViewController === self else { return }
                guard authorized else { self.viewModel.setLocation(nil); return }
                self.shouldCenterLocation = true
                self.locationManager.requestLocation()
                self.locationTimeout?.cancel()
                self.locationTimeout = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(20)) } catch { return }
                    self?.shouldCenterLocation = false
                    self?.view.showToast(text: "無法取得您的位置，請稍後重試")
                }
            }
        case .custom("fit"): self.showAllAnnotations()
        default: break
        }
    }
    func onActionBarMenuAction(_ actionBar: HMActionBarView, action: HMActionBarAction, itemID: String) {
        guard action == .custom("layers") else { return }
        self.mapView.mapType = itemID == "hybrid" ? .hybrid : .standard
        self.configureActions()
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard self.isViewLoaded else { return }
        self.refreshLocationAuthorization()
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last(where: { $0.horizontalAccuracy >= 0 }),
              manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse else { return }
        self.locationTimeout?.cancel()
        self.viewModel.setLocation(location)
        if self.shouldCenterLocation {
            self.shouldCenterLocation = false
            self.mapView.setRegion(MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 2000, longitudinalMeters: 2000), animated: true)
        }
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        self.locationTimeout?.cancel()
        self.viewModel.setLocation(nil)
        if self.shouldCenterLocation { self.view.showToast(text: "無法取得您的位置，請稍後重試") }
        self.shouldCenterLocation = false
    }
}

// MARK: - 卡片操作
extension CollectionsMapViewController: HMHotelMapCellDelegate {
    func onMapNavigationAction(hotel: Hotel, sourceView: UIView) {
        let apple = HMCommonAlertManager.Option(title: "Apple 地圖") { [weak self] in
            if !MapSearchViewModel.mapItem(for: hotel).openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving]) {
                self?.view.showToast(text: "無法開啟 Apple 地圖")
            }
        }
        let google = HMCommonAlertManager.Option(title: "Google Maps") { [weak self] in
            guard let url = URL(string: "comgooglemaps://?daddr=\(hotel.py),\(hotel.px)&directionsmode=driving"), UIApplication.shared.canOpenURL(url) else {
                self?.view.showToast(text: "尚未安裝 Google Maps"); return
            }
            UIApplication.shared.open(url)
        }
        HMCommonAlertManager.showAlert(title: "導航至 \(hotel.name)", actions: [apple, google, HMCommonAlertManager.Option(title: "取消", style: .cancel)], preferredStyle: .actionSheet, sourceView: sourceView)
    }
    func onMapNoteAction(hotel: Hotel) {
        self.viewModel.setSelectedID(hotel.id)
        self.scrollToSelection(animated: false)
        self.focusOnSelection(animated: false)
        self.flowDelegate?.nextWithRequestData(requestData: [HMCollectionsMapEntrance.description: HMCollectionsMapEntrance.note(hotel)], vcClass: CollectionsMapViewController.self)
    }
    func onMapDetailsAction(hotel: Hotel) {
        self.viewModel.setSelectedID(hotel.id)
        self.scrollToSelection(animated: false)
        self.focusOnSelection(animated: false)
        self.flowDelegate?.nextWithRequestData(requestData: [HMCollectionsMapEntrance.description: HMCollectionsMapEntrance.details(hotel)], vcClass: CollectionsMapViewController.self)
    }
}
