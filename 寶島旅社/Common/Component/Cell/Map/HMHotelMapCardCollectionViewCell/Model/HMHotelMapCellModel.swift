import Foundation

final class HMHotelMapCellModel: HMCommonCellModel {
    var hotel: Hotel?
    var ratingText = ""
    var previewText = ""
    var photoCountText = ""
    var actions: [HMPlaceCardActionModel] = [.init(action: .note), .init(action: .details)]
    var showsPersonalSummary = true
    var isFavorited = false
    var distanceText = "距離 —"
    var pinSummary = ""
    var hasNote = false
    var localCoverURL: URL?
    var remoteCoverURL: String?
}
