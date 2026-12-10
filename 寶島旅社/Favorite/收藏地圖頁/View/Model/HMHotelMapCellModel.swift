import Foundation

final class HMHotelMapCellModel: HMCommonCellModel {
    var hotel: Hotel?
    var ratingText = ""
    var previewText = ""
    var photoCountText = ""
    var noteTitle = "＋ 新增筆記"
    var distanceText = "距離 —"
    var pinSummary = ""
    var hasNote = false
    var localCoverURL: URL?
    var remoteCoverURL: String?
}
