import UIKit
import MapKit

final class MapSearchViewController: HMBaseViewController {
    private let hotelFlowController = HMHotelFlowController()
    private let mapView = MKMapView()
    private let mapSegmentedControl = UISegmentedControl(items: ["標準", "混合"])
    private let actionCapsule = UIVisualEffectView()
    private let routeButton = UIButton(type: .system)
    private let navigationButton = UIButton(type: .system)
    private let locationButton = UIButton(type: .system)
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
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = UIView()
        view.backgroundColor = .systemBackground
        mapView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapView)
        NSLayoutConstraint.activate([
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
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
        mapView.delegate = self
        mapView.showsUserLocation = true
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        setupControls()
        updateActions()

        if let hotel = viewModel.initialHotel {
            title = hotel.name
            let coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
            mapView.setRegion(MKCoordinateRegion(center: coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000), animated: false)
            refreshAnnotations()
            if let pin = mapView.annotations.compactMap({ $0 as? HotelAnnotation }).first(where: { $0.hotelID == hotel.id }) {
                mapView.selectAnnotation(pin, animated: false)
            }
        } else {
            mapView.setRegion(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 23.7, longitude: 121),
                                                latitudinalMeters: 350000, longitudinalMeters: 350000), animated: false)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if self.viewModel.isExploring && !didRequestInitialLocation {
            didRequestInitialLocation = true
            requestLocation(for: .center)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 明細推入時保留返回按鈕；地圖分頁維持原本全螢幕地圖。
        navigationController?.setNavigationBarHidden(navigationController?.viewControllers.first === self, animated: animated)
        guard self.viewModel.isExploring else {
            refreshAnnotations()
            return
        }
        dataTask = Task { [weak self] in
            try? await HotelDataManager.shared.loadData()
            guard !Task.isCancelled else { return }
            self?.refreshAnnotations()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        refreshTask?.cancel()
        dataTask?.cancel()
        cancelPlanning()
        finishLocationRequest()
    }

    private func setupControls() {
        mapSegmentedControl.selectedSegmentIndex = 0
        mapSegmentedControl.backgroundColor = .secondarySystemBackground
        mapSegmentedControl.addTarget(self, action: #selector(mapTypeChanged), for: .valueChanged)
        mapSegmentedControl.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapSegmentedControl)

        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = true
            actionCapsule.effect = glass
            actionCapsule.cornerConfiguration = .capsule()
        } else {
            actionCapsule.effect = UIBlurEffect(style: .systemMaterial)
            actionCapsule.layer.cornerRadius = 28
            actionCapsule.clipsToBounds = true
        }
        actionCapsule.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(actionCapsule)
        configure(routeButton, symbol: "point.topleft.down.to.point.bottomright.curvepath", label: "路徑規劃", action: #selector(planRoute))
        configure(navigationButton, symbol: "arrow.triangle.turn.up.right.diamond.fill", label: "導航", action: #selector(showNavigation))
        configure(locationButton, symbol: "location.fill", label: "我的位置", action: #selector(centerOnUser))
        let stack = UIStackView(arrangedSubviews: [routeButton, separator(), navigationButton, separator(), locationButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        actionCapsule.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            mapSegmentedControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            mapSegmentedControl.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            mapSegmentedControl.widthAnchor.constraint(equalToConstant: 180),
            actionCapsule.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            actionCapsule.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            actionCapsule.widthAnchor.constraint(equalToConstant: 56),
            stack.topAnchor.constraint(equalTo: actionCapsule.contentView.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: actionCapsule.contentView.bottomAnchor, constant: -6),
            stack.centerXAnchor.constraint(equalTo: actionCapsule.contentView.centerXAnchor)
        ])
    }

    private func configure(_ button: UIButton, symbol: String, label: String, action: Selector) {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: symbol)
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
        button.configuration = configuration
        button.tintColor = .label
        button.accessibilityLabel = label
        button.accessibilityIdentifier = "map." + label
        button.addTarget(self, action: action, for: .touchUpInside)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 52),
            button.heightAnchor.constraint(equalToConstant: 52)
        ])
    }

    private func separator() -> UIView {
        let line = UIView()
        line.backgroundColor = .separator
        NSLayoutConstraint.activate([
            line.heightAnchor.constraint(equalToConstant: 0.5),
            line.widthAnchor.constraint(equalToConstant: 28)
        ])
        return line
    }

    private func updateActions() {
        let hasDestination = viewModel.selectedHotel != nil
        routeButton.isEnabled = hasDestination && !isPlanningRoute
        navigationButton.isEnabled = hasDestination
        routeButton.configuration?.showsActivityIndicator = isPlanningRoute
        routeButton.accessibilityLabel = routeOverlay == nil ? "路徑規劃" : "清除路徑"
        routeButton.tintColor = routeOverlay == nil ? .label : .systemBlue
        let destination = viewModel.selectedHotel?.name ?? "請先點選地圖上的旅店"
        routeButton.accessibilityHint = destination
        navigationButton.accessibilityHint = destination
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
        guard routeOverlay == nil else { return }
        if let circleOverlay { mapView.removeOverlay(circleOverlay) }
        circleOverlay = nil
        if self.viewModel.isExploring {
            let circle = MKCircle(center: mapView.centerCoordinate, radius: Double(self.viewModel.preferences.radius.rawValue))
            circleOverlay = circle
            mapView.addOverlay(circle)
        }
        let wanted = viewModel.getAnnotations(for: mapView.centerCoordinate)
        let ids = Set(wanted.map(\.hotelID))
        let existing = mapView.annotations.compactMap { $0 as? HotelAnnotation }
        mapView.removeAnnotations(existing.filter { !ids.contains($0.hotelID) })
        let existingIDs = Set(existing.map(\.hotelID))
        mapView.addAnnotations(wanted.filter { !existingIDs.contains($0.hotelID) })
        // 保持 annotation identity，避免每次平移都關閉選取氣泡。
        for pin in existing {
            pin.isFavorited = RealmManager.shard?.isHotelFavorited(id: pin.hotelID) ?? false
            if let marker = mapView.view(for: pin) as? MKMarkerAnnotationView { style(marker, for: pin) }
        }
    }

    @objc private func mapTypeChanged() {
        mapView.mapType = mapSegmentedControl.selectedSegmentIndex == 0 ? .standard : .hybrid
    }

    @objc private func centerOnUser() {
        requestLocation(for: .center)
    }

    @objc private func planRoute() {
        if routeOverlay != nil {
            clearRoute()
            refreshAnnotations()
            return
        }
        guard let hotel = viewModel.selectedHotel else { return }
        isPlanningRoute = true
        updateActions()
        requestLocation(for: .route(hotelID: hotel.id))
    }

    /// 經統一權限入口確認後執行定位，忽略離頁或被新請求取代的回呼。
    /// - Parameter action: 定位成功後要執行的動作。
    private func requestLocation(for action: LocationAction) {
        // 同一頁只保留最後一次定位意圖，避免回呼把旅店焦點拉回使用者。
        cancelPlanning()
        locationAction = action
        if case .route = action { isPlanningRoute = true }
        updateActions()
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
        locationManager.requestLocation()
        locationTimeout?.cancel()
        locationTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(20)) } catch { return }
            self?.finishLocationRequest()
            self?.view.showToast(text: "無法取得您的位置，請稍後重試")
        }
    }

    private func finishLocationRequest() {
        self.permissionRequestID += 1
        locationTimeout?.cancel()
        locationTimeout = nil
        locationAction = nil
        locationManager.stopUpdatingLocation()
        isPlanningRoute = false
        updateActions()
    }

    private func calculateRoute(to hotelID: String) {
        guard viewModel.selectedHotel?.id == hotelID else { return }
        isPlanningRoute = true
        updateActions()
        routeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let route = try await viewModel.calculateRoute()
                guard !Task.isCancelled, viewModel.selectedHotel?.id == hotelID else { return }
                clearRoute()
                if let circleOverlay { mapView.removeOverlay(circleOverlay) }
                circleOverlay = nil
                routeOverlay = route.polyline
                mapView.addOverlay(route.polyline, level: .aboveRoads)
                mapView.setVisibleMapRect(route.polyline.boundingMapRect,
                                          edgePadding: UIEdgeInsets(top: view.safeAreaInsets.top + 70, left: 40,
                                                                    bottom: view.safeAreaInsets.bottom + 40, right: 100),
                                          animated: true)
            } catch {
                guard !Task.isCancelled else { return }
                view.showToast(text: "路徑規劃失敗，請稍後重試")
            }
            isPlanningRoute = false
            updateActions()
        }
    }

    private func cancelPlanning() {
        routeTask?.cancel()
        routeTask = nil
        viewModel.cancelRoute()
        isPlanningRoute = false
        updateActions()
    }

    private func clearRoute() {
        if let routeOverlay { mapView.removeOverlay(routeOverlay) }
        routeOverlay = nil
        updateActions()
    }

    @objc private func showNavigation() {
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
                                       preferredStyle: .actionSheet, sourceView: self.navigationButton)
    }
}

extension MapSearchViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let action = locationAction,
              let location = locations.last(where: { $0.horizontalAccuracy >= 0 }) else { return }
        finishLocationRequest()
        switch action {
        case .center:
            mapView.setRegion(MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 2000, longitudinalMeters: 2000), animated: true)
        case .route(let hotelID):
            calculateRoute(to: hotelID)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard locationAction != nil else { return }
        finishLocationRequest()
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
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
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
        let image = UIImageView(frame: CGRect(x: 0, y: 0, width: 45, height: 45))
        image.contentMode = .scaleAspectFill
        image.layer.cornerRadius = 6
        image.clipsToBounds = true
        image.backgroundColor = .secondarySystemBackground
        marker.leftCalloutAccessoryView = image
        marker.rightCalloutAccessoryView = self.viewModel.isExploring ? UIButton(type: .detailDisclosure) : nil
        style(marker, for: pin)
        return marker
    }

    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        guard let pin = view.annotation as? HotelAnnotation else { return }
        if viewModel.selectedHotel?.id != pin.hotelID {
            cancelPlanning()
            finishLocationRequest()
            clearRoute()
            viewModel.selectHotel(id: pin.hotelID)
            if !self.viewModel.isExploring { title = viewModel.selectedHotel?.name }
        }
        updateActions()
        if let marker = view as? MKMarkerAnnotationView { style(marker, for: pin) }
        guard let image = view.leftCalloutAccessoryView as? UIImageView else { return }
        Task {
            let loaded = await image.loadImage(from: pin.imageUrl)
            if view.annotation === pin { image.image = loaded ?? UIImage(named: "iconError") }
        }
    }

    func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
        guard self.viewModel.isExploring,
              let pin = view.annotation as? HotelAnnotation,
              let hotel = viewModel.hotel(id: pin.hotelID) else { return }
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
