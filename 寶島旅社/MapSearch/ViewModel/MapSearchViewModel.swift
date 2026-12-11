import UIKit
import MapKit

/// 地圖入口決定探索周邊或只顯示指定旅店。
enum HMMapEntry {
    case explore
    case hotel(Hotel)
}

@MainActor
final class MapSearchViewModel {
    private(set) var selectedHotel: Hotel?
    private(set) var filteredHotels: [Hotel] = []
    private(set) var resultCount = 0
    private var directions: MKDirections?
    let entry: HMMapEntry
    let preferences: HMMapPreferences

    var initialHotel: Hotel? {
        if case .hotel(let hotel) = self.entry { return hotel }
        return nil
    }

    var isExploring: Bool {
        if case .explore = self.entry { return true }
        return false
    }

    init(entry: HMMapEntry, preferences: HMMapPreferences = .shared) {
        self.preferences = preferences
        self.entry = entry
        self.selectedHotel = self.initialHotel
    }

    /// 依地圖中心與半徑更新結果，移除範圍外選取並回傳對應圖針；明細入口保留指定旅宿。
    func getAnnotations(for center: CLLocationCoordinate2D) -> [HotelAnnotation] {
        if let initialHotel {
            // 明細入口只呈現傳入的旅店，不搜尋附近旅店。
            filteredHotels = [initialHotel]
        } else {
            let location = CLLocation(latitude: center.latitude, longitude: center.longitude)
            filteredHotels = HotelDataManager.shared.allHotels.filter {
                CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: $0.py, longitude: $0.px)) &&
                location.distance(from: CLLocation(latitude: $0.py, longitude: $0.px)) <= Double(self.preferences.radius.rawValue)
            }
        }
        self.resultCount = self.filteredHotels.count
        // 一般探索只顯示搜尋範圍內旅宿；路線預覽由頁面保留當次結果。
        if let selectedHotel = self.selectedHotel,
           !self.filteredHotels.contains(where: { $0.id == selectedHotel.id }) {
            self.selectedHotel = nil
        }
        if self.selectedHotel == nil {
            self.selectedHotel = self.filteredHotels.first
        }
        return filteredHotels.map { hotel in
            let annotation = HotelAnnotation()
            annotation.coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
            annotation.title = hotel.name
            annotation.subtitle = hotel.hotelClass.description
            annotation.hotelID = hotel.id
            annotation.imageUrl = hotel.images.first?.url ?? ""
            annotation.isFavorited = RealmManager.shard?.isHotelFavorited(id: hotel.id) ?? false
            return annotation
        }
    }

    /// 以目前收藏狀態建立共用卡片，距離以使用者位置計算。
    func cardModel(for hotel: Hotel, location: CLLocation?) -> HMHotelMapCellModel {
        let model = HMHotelMapCellModel()
        model.hotel = hotel
        model.titleText = hotel.name
        model.subTitleText = hotel.hotelClass.description
        model.remoteCoverURL = hotel.images.first?.url
        let favorited = RealmManager.shard?.isHotelFavorited(id: hotel.id) ?? false
        model.isFavorited = favorited
        model.showsPersonalSummary = false
        model.actions = [.init(action: .favorite, title: favorited ? "已收藏" : "收藏", isSelected: favorited),
                         .init(action: .route), .init(action: .navigation)]
        if favorited, let manager = RealmManager.shard,
           let note = try? HMHotelNoteStore(realmManager: manager).fetchNote(hotelID: hotel.id) {
            model.hasNote = note.hasNote
        }
        model.pinSummary = hotel.name
        if let location {
            model.distanceText = String(format: "距離 %.1f 公里", location.distance(from: CLLocation(latitude: hotel.py, longitude: hotel.px)) / 1000)
        }
        return model
    }

    /// 將收藏狀態轉為圖針模型，選取狀態取自同一份目的地資料。
    func annotationModel(for hotel: Hotel) -> HMHotelMapAnnotationModel {
        let card = self.cardModel(for: hotel, location: nil)
        return HMHotelMapAnnotationModel(title: hotel.name, summary: hotel.name,
            status: card.hasNote ? .noted : (card.isFavorited ? .favorite : .standard),
            isSelected: hotel.id == self.selectedHotel?.id)
    }

    func hotel(id: String) -> Hotel? {
        if selectedHotel?.id == id { return selectedHotel }
        return filteredHotels.first { $0.id == id }
    }

    /// 手動拖曳地圖時取消選取，搜尋結果與目的地不維護平行狀態。
    func setSelectionCleared() {
        self.selectedHotel = nil
    }

    /// 選取目前搜尋結果中的旅宿。
    func selectHotel(id: String) {
        selectedHotel = hotel(id: id)
    }

    func calculateRoute() async throws -> MKRoute {
        guard let selectedHotel else { throw RouteError.noDestination }
        cancelRoute()
        let request = MKDirections.Request()
        request.source = .forCurrentLocation()
        request.destination = Self.mapItem(for: selectedHotel)
        request.transportType = .automobile
        let calculation = MKDirections(request: request)
        directions = calculation
        let response = try await calculation.calculate()
        try Task.checkCancellation()
        guard let route = response.routes.first else { throw RouteError.noRoute }
        return route
    }

    func cancelRoute() {
        directions?.cancel()
        directions = nil
    }

    static func mapItem(for hotel: Hotel) -> MKMapItem {
        let coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
        let item: MKMapItem
        if #available(iOS 26.0, *) {
            item = MKMapItem(location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude), address: nil)
        } else {
            item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        }
        item.name = hotel.name
        return item
    }

    enum RouteError: LocalizedError {
        case noDestination
        case noRoute

        var errorDescription: String? {
            switch self {
            case .noDestination: return "請先選擇旅店"
            case .noRoute: return "找不到可用的開車路線"
            }
        }
    }
}
