import UIKit
import MapKit

final class MapSearchViewController: HMBaseViewController {
    private let hotelFlowController = HMHotelFlowController()
    @IBOutlet private weak var mapView: MKMapView!
    @IBOutlet private weak var mapSegmentedControl: UISegmentedControl!
    @IBOutlet private weak var actionBar: HMActionBarView!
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
        self.mapSegmentedControl.accessibilityLabel = "地圖類型"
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
        
        self.refreshTask?.cancel()
        self.dataTask?.cancel()
        self.cancelPlanning()
        self.finishLocationRequest()
    }

    /// 同步目的地、路線載入及清除路徑狀態到共用操作列。
    private func updateActions() {
        let hasDestination = self.viewModel.selectedHotel != nil
        let destination = self.viewModel.selectedHotel?.name ?? "請先點選地圖上的旅店"
        self.actionBar.configure(with: [
            HMActionBarItem(action: .route, symbol: "point.topleft.down.to.point.bottomright.curvepath",
                            title: self.routeOverlay == nil ? "路徑規劃" : "清除路徑",
                            isEnabled: hasDestination, isLoading: self.isPlanningRoute,
                            tintColor: self.routeOverlay == nil ? .label : .systemBlue,
                            accessibilityHint: destination, accessibilityIdentifier: "map.路徑規劃"),
            
            HMActionBarItem(action: .navigation,
                            symbol: "arrow.triangle.turn.up.right.diamond.fill",
                            title: "導航",
                            isEnabled: hasDestination,
                            accessibilityHint: destination,
                            accessibilityIdentifier: "map.導航"),
            
            HMActionBarItem(action: .userLocation,
                            symbol: "location.fill",
                            title: "我的位置",
                            accessibilityIdentifier: "map.我的位置")
        ])
    }

    /// 更新範圍與現有標記，路線預覽期間保留目的地與路線。
    private func setMapPreferencesChanged() {
        self.refreshAnnotations()
        for pin in self.mapView.annotations.compactMap({ $0 as? HotelAnnotation }) {
            if let marker = self.mapView.view(for: pin) as? MKMarkerAnnotationView {
                self.style(marker, for: pin)
            }
        }
    }

    private func refreshAnnotations() {
        // 路線預覽期間保留目的地與路線，不因自動縮放重新搜尋或移除標記。
        guard  self.routeOverlay == nil else { return }
        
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
        
        // 保持 annotation identity，避免每次平移都關閉選取氣泡。
        for pin in existing {
            pin.isFavorited = RealmManager.shard?.isHotelFavorited(id: pin.hotelID) ?? false
            if let marker =  self.mapView.view(for: pin) as? MKMarkerAnnotationView {
                self.style(marker, for: pin)
            }
        }
    }

    /// 切換標準與混合地圖。
    @IBAction private func mapTypeChanged(_ sender: UISegmentedControl) {
        self.mapView.mapType =  self.mapSegmentedControl.selectedSegmentIndex == 0 ? .standard : .hybrid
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
                self.mapView.setVisibleMapRect(route.polyline.boundingMapRect,
                                               edgePadding: UIEdgeInsets(top: view.safeAreaInsets.top + 70, left: 40,
                                                                         bottom: view.safeAreaInsets.bottom + 40, right: 100),
                                               animated: true)
            } catch {
                guard !Task.isCancelled else { return }
                view.showToast(text: "路徑規劃失敗，請稍後重試")
            }
            self.isPlanningRoute = false
            self.updateActions()
        }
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

    private func style(_ marker: MKMarkerAnnotationView, for pin: HotelAnnotation) {
        marker.markerTintColor = pin.isFavorited ? .orangeRed : .sageGreen
        marker.glyphImage = UIImage(systemName: pin.isFavorited ? "heart.fill" : self.viewModel.preferences.pinStyle.symbol)
        marker.displayPriority = pin.hotelID == viewModel.selectedHotel?.id || pin.isFavorited ? .required : .defaultLow
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let pin = annotation as? HotelAnnotation else { return nil }
        let identifier = "HotelAnnotationView"
        let marker = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: pin, reuseIdentifier: identifier)
        marker.annotation = pin
        marker.canShowCallout = true
        marker.tintColor = .orange
        
        let image = UIImageView(frame: CGRect(x: 0, y: 0, width: 45, height: 45))
        image.contentMode = .scaleAspectFill
        image.layer.cornerRadius = 6
        image.clipsToBounds = true
        image.backgroundColor = .secondarySystemBackground
        
        marker.leftCalloutAccessoryView = image
        marker.rightCalloutAccessoryView = self.viewModel.isExploring ? UIButton(type: .detailDisclosure) : nil
        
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
        
        if let marker = view as? MKMarkerAnnotationView {
            self.style(marker, for: pin)
        }
        
        guard let image = view.leftCalloutAccessoryView as? UIImageView else { return }
        
        Task {
            let loaded = await image.loadImage(from: pin.imageUrl)
            
            if view.annotation === pin {
                image.image = loaded ?? UIImage(named: "iconError")
            }
        }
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
