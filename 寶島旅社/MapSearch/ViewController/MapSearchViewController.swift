import UIKit
import MapKit

final class MapSearchViewController: HMBaseViewController {
    private let hotelFlowController = HMHotelFlowController()
    
    @IBOutlet private weak var mapView: MKMapView!
    @IBOutlet private weak var radiusButton: UIButton!
    @IBOutlet private weak var collectionView: UICollectionView!
    @IBOutlet private weak var positionLabel: UILabel!
    @IBOutlet private weak var actionBar: HMActionBarView!
    
    private var cardWidth: CGFloat = 0
    private var isPanningMap = false
   
    private let locationManager = CLLocationManager()
    private let viewModel: MapSearchViewModel
    private var circleOverlay: MKCircle?
    private var routeOverlay: MKPolyline?
    private var refreshTask: Task<Void, Never>?
    private var routeTask: Task<Void, Never>?
    private var dataChangesTask: Task<Void, Never>?
    private var preferencesTask: Task<Void, Never>?
    deinit {
        self.dataChangesTask?.cancel()
        self.preferencesTask?.cancel()
    }

    private var dataTask: Task<Void, Never>?
    private var locationTimeout: Task<Void, Never>?
    private var locationAction: LocationAction?
    private var isPlanningRoute = false
    private var didRequestInitialLocation = false
    private var permissionRequestID = 0

    private enum LocationAction {
        case center
        case route(hotelID: String)
    }

    init(viewModel: MapSearchViewModel) {
        self.viewModel = viewModel
        super.init(nibName: MapSearchViewController.className, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.preferencesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmMapPreferencesDidChange) {
                guard !Task.isCancelled else { return }
                self?.setMapPreferencesChanged()
            }
        }
        self.dataChangesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmHotelDataDidChange) {
                guard !Task.isCancelled else { return }
                self?.refreshAnnotations()
            }
        }
        self.locationManager.delegate = self
        self.locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        self.actionBar.delegate = self
        let pan = UIPanGestureRecognizer(target: self, action: #selector(self.onMapPanAction(_:)))
        pan.cancelsTouchesInView = false
        pan.delegate = self
        self.mapView.addGestureRecognizer(pan)
        self.mapView.insetsLayoutMarginsFromSafeArea = false
        self.collectionView.decelerationRate = .fast
        self.collectionView.contentInsetAdjustmentBehavior = .never
        self.radiusButton.accessibilityLabel = "搜尋半徑與結果筆數"
        var configuration: UIButton.Configuration
        if #available(iOS 26.0, *) { configuration = .glass() } else { configuration = .gray() }
        configuration.cornerStyle = .capsule
        configuration.baseForegroundColor = .label
        self.radiusButton.configuration = configuration
        self.updateActions()

        if let hotel =  self.viewModel.initialHotel {
            title = hotel.name
            let coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
            self.mapView.setRegion(MKCoordinateRegion(center: coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000), animated: false)
            self.refreshAnnotations()
            
            if let pin = self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }).first(where: { $0.hotelID == hotel.id }) {
                self.mapView.selectAnnotation(pin, animated: false)
            }
        } else {
            self.mapView.setRegion(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 23.7, longitude: 121),
                                                      latitudinalMeters: 350000, longitudinalMeters: 350000), animated: false)
        }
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
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        if self.viewModel.isExploring && !self.didRequestInitialLocation {
            self.didRequestInitialLocation = true
            self.requestLocation(for: .center)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 明細推入時保留返回按鈕；地圖分頁維持原本全螢幕地圖。
        navigationController?.setNavigationBarHidden(navigationController?.viewControllers.first === self, animated: animated)
        
        guard self.viewModel.isExploring else {
            self.refreshAnnotations()
            return
        }
        
        self.dataTask = Task { [weak self] in
            try? await HotelDataManager.shared.loadData()
            guard !Task.isCancelled else { return }
            self?.refreshAnnotations()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        
        self.isPanningMap = false
        self.refreshTask?.cancel()
        self.dataTask?.cancel()
        self.cancelPlanning()
        self.finishLocationRequest()
    }

    /// 同步目的地、路線載入及清除路徑狀態到共用操作列。
    private func updateActions() {
        self.actionBar.configureMap(mapType: self.mapView.mapType)
        for indexPath in self.collectionView.indexPathsForVisibleItems {
            guard self.viewModel.filteredHotels.indices.contains(indexPath.item),
                  let cell = self.collectionView.cellForItem(at: indexPath) as? HMHotelMapCardCollectionViewCell else { continue }
            let selected = self.viewModel.filteredHotels[indexPath.item].id == self.viewModel.selectedHotel?.id
            cell.updateRoute(isLoading: selected && self.isPlanningRoute, hasRoute: selected && self.routeOverlay != nil)
        }
    }

    /// 更新範圍與現有標記，路線預覽期間保留目的地與路線。
    private func setMapPreferencesChanged() {
        self.refreshAnnotations()
        for pin in self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }) {
            if let marker = self.mapView.view(for: pin) as? HMHotelMapAnnotationView {
                self.style(marker, for: pin)
            }
        }
    }

    private func refreshAnnotations() {
        guard !self.isPanningMap else { return }
        // 路線預覽期間保留目的地與路線，不因自動縮放重新搜尋或移除標記。
        guard self.routeOverlay == nil else {
            self.updateResults()
            return
        }
        
        if let circleOverlay {
            self.mapView.removeOverlay(circleOverlay)
        }
        
        self.circleOverlay = nil
        
        if self.viewModel.isExploring {
            let circle = MKCircle(center:  self.mapView.centerCoordinate, radius: Double(self.viewModel.preferences.radius.rawValue))
            self.circleOverlay = circle
            self.mapView.addOverlay(circle)
        }
        
        let wanted =  self.viewModel.getAnnotations(for: mapView.centerCoordinate)
        let ids = Set(wanted.map(\.hotelID))
        let existing =  self.mapView.annotations.compactMap { $0 as? HotelAnnotation }
        self.mapView.removeAnnotations(existing.filter { !ids.contains($0.hotelID) })
        
        let existingIDs = Set(existing.map(\.hotelID))
        self.mapView.addAnnotations(wanted.filter { !existingIDs.contains($0.hotelID) })
        self.updateResults()
        
        // 保持 annotation identity，避免每次平移都關閉選取氣泡。
        for pin in existing {
            pin.isFavorited = RealmManager.shard?.isHotelFavorited(id: pin.hotelID) ?? false
            if let marker =  self.mapView.view(for: pin) as? HMHotelMapAnnotationView {
                self.style(marker, for: pin)
            }
        }
    }


    /// 取得定位並置中地圖。
    private func centerOnUser() {
        self.requestLocation(for: .center)
    }

    /// 規劃路徑，已有路徑時清除預覽。
    private func planRoute() {
        if  self.routeOverlay != nil {
            self.clearRoute()
            self.refreshAnnotations()
            return
        }
        
        guard let hotel =  self.viewModel.selectedHotel else { return }
        self.isPlanningRoute = true
        self.updateActions()
        self.requestLocation(for: .route(hotelID: hotel.id))
    }

    /// 經統一權限入口確認後執行定位，忽略離頁或被新請求取代的回呼。
    /// - Parameter action: 定位成功後要執行的動作。
    private func requestLocation(for action: LocationAction) {
        // 同一頁只保留最後一次定位意圖，避免回呼把旅店焦點拉回使用者。
        self.cancelPlanning()
        self.locationAction = action
        
        if case .route = action {
            self.isPlanningRoute = true
        }
        
        self.updateActions()
        self.permissionRequestID += 1
        let requestID = self.permissionRequestID
        
        HMPermissionHelper.automaticallyPermissionAuthorized(kind: .location) { [weak self] authorized in
            guard let self, self.permissionRequestID == requestID,
                  self.locationAction != nil else { return }
            if authorized {
                self.startLocationRequest()
            } else {
                self.finishLocationRequest()
            }
        }
    }

    private func startLocationRequest() {
        self.locationManager.requestLocation()
        self.locationTimeout?.cancel()
        self.locationTimeout = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(20))
            } catch {
                return
            }
            self?.finishLocationRequest()
            self?.view.showToast(text: "無法取得您的位置，請稍後重試")
        }
    }

    private func finishLocationRequest() {
        self.permissionRequestID += 1
        self.locationTimeout?.cancel()
        self.locationTimeout = nil
        self.locationAction = nil
        self.locationManager.stopUpdatingLocation()
        self.isPlanningRoute = false
        self.updateActions()
    }

    private func calculateRoute(to hotelID: String) {
        guard viewModel.selectedHotel?.id == hotelID else { return }
        self.isPlanningRoute = true
        self.updateActions()
        
        self.routeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let route = try await self.viewModel.calculateRoute()
                guard !Task.isCancelled, self.viewModel.selectedHotel?.id == hotelID else { return }
                self.clearRoute()
                
                if let circleOverlay {
                    self.mapView.removeOverlay(circleOverlay)
                }
                
                self.circleOverlay = nil
                self.routeOverlay = route.polyline
                self.mapView.addOverlay(route.polyline, level: .aboveRoads)
                self.fitRoute(route.polyline)
            } catch {
                guard !Task.isCancelled else { return }
                view.showToast(text: "路徑規劃失敗，請稍後重試")
            }
            self.isPlanningRoute = false
            self.updateActions()
        }
    }

    /// 依實際卡片與工具列邊界只留必要空間，避免與 layoutMargins 重複放大。
    private func fitRoute(_ polyline: MKPolyline) {
        self.view.layoutIfNeeded()
        let bounds = self.mapView.bounds
        let radiusFrame = self.radiusButton.convert(self.radiusButton.bounds, to: self.mapView)
        let cardsFrame = self.positionLabel.convert(self.positionLabel.bounds, to: self.mapView)
        let toolbarFrame = self.actionBar.convert(self.actionBar.bounds, to: self.mapView)
        let padding = UIEdgeInsets(
            top: self.radiusButton.isHidden ? self.view.safeAreaInsets.top + 12 : radiusFrame.maxY + 12,
            left: 16,
            bottom: self.collectionView.isHidden ? self.view.safeAreaInsets.bottom + 12 : bounds.maxY - cardsFrame.minY + 12,
            right: bounds.maxX - toolbarFrame.minX + 12
        )
        let camera = self.mapView.camera
        camera.pitch = 0
        camera.heading = 0
        self.mapView.setCamera(camera, animated: false)
        self.mapView.setVisibleMapRect(polyline.boundingMapRect, edgePadding: padding, animated: true)
    }

    private func cancelPlanning() {
        self.routeTask?.cancel()
        self.routeTask = nil
        self.viewModel.cancelRoute()
        self.isPlanningRoute = false
        self.updateActions()
    }

    private func clearRoute() {
        if let routeOverlay {
            self.mapView.removeOverlay(routeOverlay)
        }
        self.routeOverlay = nil
        self.updateActions()
    }

    /// 從點擊的操作列按鈕顯示導航選單。
    private func showNavigation(from sourceView: UIView) {
        guard let hotel = viewModel.selectedHotel else { return }

        let apple = HMCommonAlertManager.Option(title: "Apple 地圖") { [weak self] in
            let success = MapSearchViewModel.mapItem(for: hotel).openInMaps(
                launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
            if !success { self?.view.showToast(text: "無法開啟 Apple 地圖") }
        }
        let google = HMCommonAlertManager.Option(title: "Google Maps") { [weak self] in
            guard let url = URL(string: "comgooglemaps://?daddr=\(hotel.py),\(hotel.px)&directionsmode=driving"),
                  UIApplication.shared.canOpenURL(url) else {
                self?.view.showToast(text: "尚未安裝 Google Maps")
                return
            }
            UIApplication.shared.open(url, options: [:]) { success in
                if !success { self?.view.showToast(text: "無法開啟 Google Maps") }
            }
        }
        
        HMCommonAlertManager.showAlert(title: "導航至 \(hotel.name)",
                                       actions: [apple, google, HMCommonAlertManager.Option(title: "取消", style: .cancel)],
                                       preferredStyle: .actionSheet, sourceView: sourceView)
    }
}

// MARK: - CLLocationManagerDelegate
extension MapSearchViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let action = self.locationAction,
              let location = locations.last(where: { $0.horizontalAccuracy >= 0 }) else { return }
        self.finishLocationRequest()
        switch action {
        case .center:
            self.updateResults()
            self.mapView.setRegion(MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 2000, longitudinalMeters: 2000), animated: true)
        case .route(let hotelID):
            self.calculateRoute(to: hotelID)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard locationAction != nil else { return }
        self.finishLocationRequest()
        view.showToast(text: "無法取得您的位置，請稍後重試")
    }
}

// MARK: - Flow Display Updates
extension MapSearchViewController {
    /// 置中並選取旅店，導頁由 Flow 負責。
    /// - Parameter hotel: 明細頁要求顯示的旅店。
    func focusOnHotel(_ hotel: Hotel) {
        guard self.viewModel.isExploring else { return }
        self.cancelPlanning()
        self.finishLocationRequest()
        self.clearRoute()
        self.viewModel.selectHotel(id: hotel.id)
        let coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
        self.mapView.setRegion(
            MKCoordinateRegion(center: coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000),
            animated: false
        )
        self.refreshAnnotations()
        if let pin = self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }).first(where: { $0.hotelID == hotel.id }) {
            self.mapView.selectAnnotation(pin, animated: false)
        }
        self.updateActions()
    }
}

// MARK: - MKMapViewDelegate
extension MapSearchViewController: MKMapViewDelegate {
    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
        self.refreshTask?.cancel()
        self.refreshTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(150))
            } catch {
                return
            }
            self?.refreshAnnotations()
        }
    }

    /// 共用圖針保留收藏與筆記辨識，選取時顯示旅宿名稱。
    private func style(_ marker: HMHotelMapAnnotationView, for pin: HotelAnnotation) {
        guard let hotel = self.viewModel.hotel(id: pin.hotelID) else { return }
        marker.configure(with: self.viewModel.annotationModel(for: hotel))
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let pin = annotation as? HotelAnnotation else { return nil }
        let identifier = "HotelAnnotationView"
        let marker = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? HMHotelMapAnnotationView
            ?? HMHotelMapAnnotationView(annotation: pin, reuseIdentifier: identifier)
        marker.annotation = pin
        self.style(marker, for: pin)
        return marker
    }

    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        guard let pin = view.annotation as? HotelAnnotation else { return }
        if self.viewModel.selectedHotel?.id != pin.hotelID {
            self.cancelPlanning()
            self.finishLocationRequest()
            self.clearRoute()
            self.viewModel.selectHotel(id: pin.hotelID)
            
            if !self.viewModel.isExploring {
                title = self.viewModel.selectedHotel?.name
            }
        }
        
        self.updateActions()
        
        if let marker = view as? HMHotelMapAnnotationView {
            self.style(marker, for: pin)
        }
        
        self.updateResults()
    }

    func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
        guard self.viewModel.isExploring,
              let pin = view.annotation as? HotelAnnotation,
              let hotel = self.viewModel.hotel(id: pin.hotelID) else { return }
        self.hotelFlowController.start(entrance: .details(hotel), source: .explore(self), from: self)
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let line = overlay as? MKPolyline {
            let renderer = MKPolylineRenderer(polyline: line)
            renderer.strokeColor = .systemBlue
            renderer.lineWidth = 5
            return renderer
        }
        if let circle = overlay as? MKCircle {
            let renderer = MKCircleRenderer(circle: circle)
            renderer.strokeColor = .systemRed
            renderer.lineWidth = 1
            return renderer
        }
        return MKOverlayRenderer(overlay: overlay)
    }
}

// MARK: - HMActionBarViewDelegate
extension MapSearchViewController: HMActionBarViewDelegate {
    /// 圖層選單切換標準與混合地圖。
    func onActionBarMenuAction(_ actionBar: HMActionBarView, action: HMActionBarAction, itemID: String) {
        guard action == .custom("layers") else { return }
        self.mapView.mapType = itemID == "hybrid" ? .hybrid : .standard
        self.updateActions()
    }

    /// 共用元件僅回報點擊，定位與導航流程由地圖頁處理。
    func onActionBarAction(_ actionBar: HMActionBarView, action: HMActionBarAction, sourceView: UIView) {
        switch action {
        case .route:
            self.planRoute()
        case .navigation:
            self.showNavigation(from: sourceView)
        case .userLocation:
            self.centerOnUser()
        default:
            break
        }
    }
}

// MARK: - 搜尋卡片與半徑
extension MapSearchViewController: UICollectionViewDataSource, UICollectionViewDelegate, HMHotelMapCellDelegate {
    /// 同步半徑選單、範圍內筆數與選取卡片。
    private func updateResults() {
        let radius = self.viewModel.preferences.radius
        let title = radius == .small ? "500 公尺" : "\(radius.rawValue / 1000) 公里"
        self.radiusButton.setTitle("\(title)內 \(self.viewModel.resultCount) 間 ▾", for: .normal)
        self.radiusButton.isHidden = !self.viewModel.isExploring
        self.radiusButton.menu = UIMenu(children: HMMapRadius.allCases.map { option in
            UIAction(title: option.title, state: option == radius ? .on : .off) { [weak self] _ in
                self?.cancelPlanning()
                self?.clearRoute()
                self?.viewModel.preferences.setRadius(option)
            }
        })
        self.radiusButton.showsMenuAsPrimaryAction = true
        let isEmpty = self.viewModel.filteredHotels.isEmpty
        self.collectionView.isHidden = isEmpty
        self.positionLabel.isHidden = isEmpty
        self.collectionView.reloadData()
        self.collectionView.layoutIfNeeded()
        if let index = self.viewModel.filteredHotels.firstIndex(where: { $0.id == self.viewModel.selectedHotel?.id }) {
            self.collectionView.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: false)
        }
        self.updatePositionLabel()
        if let pin = self.mapView.annotations.compactMap({ $0 as? HotelAnnotation })
            .first(where: { $0.hotelID == self.viewModel.selectedHotel?.id }),
           !self.mapView.selectedAnnotations.contains(where: { $0 === pin }) {
            self.mapView.selectAnnotation(pin, animated: false)
        }
        for pin in self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }) {
            if let marker = self.mapView.view(for: pin) as? HMHotelMapAnnotationView { self.style(marker, for: pin) }
        }
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        self.viewModel.filteredHotels.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.cellAutoIdentifier(HMHotelMapCardCollectionViewCell.self, indexPath: indexPath) as? HMHotelMapCardCollectionViewCell else { return UICollectionViewCell() }
        let hotel = self.viewModel.filteredHotels[indexPath.item]
        cell.configure(with: self.viewModel.cardModel(for: hotel, location: self.locationManager.location))
        cell.delegate = self
        let selected = hotel.id == self.viewModel.selectedHotel?.id
        cell.updateRoute(isLoading: selected && self.isPlanningRoute, hasRoute: selected && self.routeOverlay != nil)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let hotel = self.viewModel.filteredHotels[indexPath.item]
        self.hotelFlowController.start(entrance: .details(hotel), source: .explore(self), from: self)
    }

    /// 捲動完成選取置中的卡片，維持針與卡片一致。
    private func finishResultScroll() {
        let center = CGPoint(x: self.collectionView.contentOffset.x + self.collectionView.bounds.width / 2,
                             y: self.collectionView.bounds.height / 2)
        guard let index = self.collectionView.indexPathForItem(at: center) else { return }
        let hotel = self.viewModel.filteredHotels[index.item]
        self.selectResult(hotel)
    }

    /// 以目前顯示的卡片更新頁碼，不把頁碼變更當成圖針選取。
    private func updatePositionLabel() {
        let count = self.viewModel.filteredHotels.count
        self.positionLabel.isHidden = count == 0
        let step = max(1, self.cardWidth + 12)
        let index = min(max(0, count - 1), max(0, Int((self.collectionView.contentOffset.x / step).rounded())))
        self.positionLabel.text = "\(count == 0 ? 0 : index + 1) / \(count)"
        self.positionLabel.accessibilityLabel = "第 \(count == 0 ? 0 : index + 1) 間，共 \(count) 間旅宿"
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        self.updatePositionLabel()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { self.finishResultScroll() }
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { self.finishResultScroll() }
    }

    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        let step = max(1, self.cardWidth + 12)
        let index = max(0, min(self.viewModel.filteredHotels.count - 1, Int((targetContentOffset.pointee.x / step).rounded())))
        targetContentOffset.pointee.x = CGFloat(index) * step
    }

    /// 卡片操作先同步目的地，切換旅宿時取消舊路線。
    private func selectResult(_ hotel: Hotel) {
        if self.viewModel.selectedHotel?.id != hotel.id {
            self.cancelPlanning()
            self.finishLocationRequest()
            self.clearRoute()
            self.viewModel.selectHotel(id: hotel.id)
        }
        if let pin = self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }).first(where: { $0.hotelID == hotel.id }) {
            self.mapView.selectAnnotation(pin, animated: true)
        }
    }

    /// 依明確操作導向對應流程，不再將路線操作當成詳細資料事件。
    func onMapCardAction(_ action: HMPlaceCardAction, hotel: Hotel, sourceView: UIView) {
        switch action {
        case .favorite:
            self.onMapFavoriteAction(hotel: hotel)
        case .note:
            break
        case .route:
            self.onMapRouteAction(hotel: hotel)
        case .navigation:
            self.onMapNavigationAction(hotel: hotel, sourceView: sourceView)
        case .details:
            self.hotelFlowController.start(entrance: .details(hotel), source: .explore(self), from: self)
        }
    }

    /// 搜尋頁直接切換收藏；取消沿用既有的筆記資料刪除確認。
    private func onMapFavoriteAction(hotel: Hotel) {
        HMCollectionsFlowController.requestFavoriteChange(hotel, realmManager: RealmManager.shard) { [weak self] in
            self?.updateResults()
        }
    }

    /// 搜尋卡片的主要操作規劃所選旅宿路線。
    private func onMapRouteAction(hotel: Hotel) {
        self.selectResult(hotel)
        self.planRoute()
    }

    /// 搜尋卡片提供所選旅宿的外部導航選單。
    func onMapNavigationAction(hotel: Hotel, sourceView: UIView) {
        self.selectResult(hotel)
        self.showNavigation(from: sourceView)
    }
}

// MARK: - 手動地圖操作
extension MapSearchViewController: UIGestureRecognizerDelegate {
    /// 觀察手動平移；程式縮放路線不會觸發此手勢。
    @objc private func onMapPanAction(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .ended || gesture.state == .cancelled || gesture.state == .failed {
            self.isPanningMap = false
            self.mapView(self.mapView, regionDidChangeAnimated: false)
            return
        }
        guard gesture.state == .began else { return }
        self.isPanningMap = true
        self.refreshTask?.cancel()
        self.cancelPlanning()
        self.finishLocationRequest()
        self.clearRoute()
        self.viewModel.setSelectionCleared()
        for annotation in self.mapView.selectedAnnotations {
            self.mapView.deselectAnnotation(annotation, animated: false)
        }
        for pin in self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }) {
            if let marker = self.mapView.view(for: pin) as? HMHotelMapAnnotationView {
                self.style(marker, for: pin)
            }
        }
    }

    /// 觀察手勢與 MapKit 內建平移同時執行，不攔截地圖互動。
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}
