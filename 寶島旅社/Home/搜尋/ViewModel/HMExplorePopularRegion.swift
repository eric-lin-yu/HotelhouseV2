import Foundation

/// 熱門地區的顯示順序與查詢文字；新增或調整地區只需修改此 enum。
enum HMExplorePopularRegion: String, CaseIterable {
    case taipei = "臺北市"
    case newTaipei = "新北市"
    case taichung = "臺中市"
    case tainan = "臺南市"
    case kaohsiung = "高雄市"
    case hualien = "花蓮縣"
    case taitung = "臺東縣"
    case nantou = "南投縣"

    var title: String { String(self.rawValue.dropLast()) }
}
