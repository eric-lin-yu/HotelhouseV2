import Foundation

/// 圖針專用呈現資料，不依賴卡片或 MapKit 的 annotation 物件。
struct HMHotelMapAnnotationModel {
    enum Status {
        case standard
        case favorite
        case noted
    }

    let title: String
    let summary: String
    let status: Status
    let isSelected: Bool
}
