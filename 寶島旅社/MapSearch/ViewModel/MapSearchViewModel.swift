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
        // 目的地即使不在目前搜尋半徑內，也不能在拖動或路徑縮放時消失。
        if let selectedHotel, !filteredHotels.contains(where: { $0.id == selectedHotel.id }) {
            filteredHotels.append(selectedHotel)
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

    func hotel(id: String) -> Hotel? {
        if selectedHotel?.id == id { return selectedHotel }
        return filteredHotels.first { $0.id == id }
    }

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
