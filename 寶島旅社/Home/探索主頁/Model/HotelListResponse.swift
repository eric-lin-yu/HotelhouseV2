import Foundation

/// 政府觀光資料新版格式；與 App 的 Hotel 快取格式分開維護。
struct HotelListResponse: Decodable {
    let updateTime: String
    let hotels: [GovernmentHotel]

    enum CodingKeys: String, CodingKey {
        case updateTime = "UpdateTime"
        case hotels = "Hotels"
    }

    func normalizedHotels() throws -> [Hotel] {
        guard ISO8601DateFormatter().date(from: updateTime) != nil, !hotels.isEmpty else {
            throw HotelDownloadError.invalidDataset
        }
        let result = hotels.map { $0.hotel }
        guard result.allSatisfy({ !$0.id.isEmpty && !$0.name.isEmpty }),
              Set(result.map(\.id)).count == result.count else {
            throw HotelDownloadError.invalidDataset
        }
        return result
    }
}

struct GovernmentHotel: Decodable {
    let hotelID: String
    let hotelName: String
    let description: String?
    let positionLat: Double
    let positionLon: Double
    let hotelClasses: [Int]?
    let postalAddress: PostalAddress?
    let telephones: [Telephone]?
    let images: [Image]?
    let websiteURL: String?
    let totalRooms: Int?
    let totalCapacity: Int?
    let accessibleRooms: Int?
    let parkingSpaces: Int?
    let parkingInfo: String?
    let lowestPrice: Int?
    let ceilingPrice: Int?
    let serviceInfo: String?

    struct PostalAddress: Decodable {
        let city: String?
        let town: String?
        let zipCode: String?
        let streetAddress: String?

        enum CodingKeys: String, CodingKey {
            case city = "City", town = "Town", zipCode = "ZipCode", streetAddress = "StreetAddress"
        }
    }

    struct Telephone: Decodable {
        let tel: String?
        enum CodingKeys: String, CodingKey { case tel = "Tel" }
    }

    struct Image: Decodable {
        let url: String?
        let description: String?
        let name: String?

        enum CodingKeys: String, CodingKey {
            case url = "URL", description = "Description", name = "Name"
        }
    }

    enum CodingKeys: String, CodingKey {
        case hotelID = "HotelID", hotelName = "HotelName", description = "Description"
        case positionLat = "PositionLat", positionLon = "PositionLon"
        case hotelClasses = "HotelClasses", postalAddress = "PostalAddress"
        case telephones = "Telephones", images = "Images", websiteURL = "WebsiteURL"
        case totalRooms = "TotalRooms", totalCapacity = "TotalCapacity"
        case accessibleRooms = "AccessibleRooms", parkingSpaces = "ParkingSpaces"
        case parkingInfo = "ParkingInfo", lowestPrice = "LowestPrice"
        case ceilingPrice = "CeilingPrice", serviceInfo = "ServiceInfo"
    }

    var hotel: Hotel {
        let pictures = (images ?? []).filter { !($0.url ?? "").isEmpty }
        func picture(_ index: Int) -> String {
            pictures.indices.contains(index) ? pictures[index].url ?? "" : ""
        }
        func caption(_ index: Int) -> String {
            guard pictures.indices.contains(index) else { return "" }
            return pictures[index].description ?? pictures[index].name ?? ""
        }
        // App 目前只呈現一種類別與三張圖片；保留來源順序。
        let category = (hotelClasses ?? []).compactMap { HotelClass(rawValue: String($0)) }.first ?? .unknown
        return Hotel(
            id: hotelID, name: hotelName, description: description ?? "",
            region: postalAddress?.city, town: postalAddress?.town,
            add: postalAddress?.streetAddress, zipcode: postalAddress?.zipCode ?? "",
            px: positionLon, py: positionLat, hotelClass: category,
            tel: (telephones ?? []).compactMap(\.tel).first ?? "",
            website: websiteURL ?? "", totalNumberofRooms: totalRooms ?? 0,
            totalNumberofPeople: totalCapacity ?? 0, accessibilityRooms: accessibleRooms ?? 0,
            parkingSpace: parkingSpaces ?? 0, parkinginfo: parkingInfo ?? "",
            lowestPrice: lowestPrice ?? 0, ceilingPrice: ceilingPrice ?? 0,
            picture1: picture(0), picture2: picture(1), picture3: picture(2),
            picdescribe1: caption(0), picdescribe2: caption(1), picdescribe3: caption(2),
            serviceinfo: serviceInfo ?? ""
        )
    }
}

/// 單一旅宿基本資料
struct Hotel: Codable {
    /// 旅宿唯一識別碼
    let id: String

    /// 旅宿名稱
    let name: String

    /// 旅宿簡介說明
    let description: String

    /// 縣市名稱
    let region: String?

    /// 鄉鎮市區名稱
    let town: String?

    /// 完整地址字串
    let add: String?

    /// 郵遞區號
    let zipcode: String

    /// 經度 longitude
    let px: Double

    /// 緯度 latitude
    let py: Double

    /// 旅宿類型代碼
    let hotelClass: HotelClass

    /// 聯絡電話（原始格式，未正規化）
    let tel: String

    /// 官方網站 URL（可能為空字串）
    let website: String

    /// 總房間數
    let totalNumberofRooms: Int

    /// 可容納總人數
    let totalNumberofPeople: Int

    /// 無障礙房間數
    let accessibilityRooms: Int

    /// 停車位總數
    let parkingSpace: Int

    /// 停車資訊說明
    let parkinginfo: String

    /// 最低房價
    let lowestPrice: Int

    /// 最高房價
    let ceilingPrice: Int

    /// 圖片一 URL
    let picture1: String

    /// 圖片二 URL
    let picture2: String

    /// 圖片三 URL
    let picture3: String

    /// 圖片一描述文字
    let picdescribe1: String

    /// 圖片二描述文字
    let picdescribe2: String

    /// 圖片三描述文字
    let picdescribe3: String

    /// 服務設施資訊
    let serviceinfo: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case description = "Description"
        case region = "Region"
        case town = "Town"
        case add = "Add"
        case zipcode = "Zipcode"

        case px = "Px"
        case py = "Py"

        case hotelClass = "Class"
        case tel = "Tel"
        case website = "Website"

        case totalNumberofRooms = "TotalNumberofRooms"
        case totalNumberofPeople = "TotalNumberofPeople"
        case accessibilityRooms = "AccessibilityRooms"
        case parkingSpace = "ParkingSpace"
        case parkinginfo = "Parkinginfo"

        case lowestPrice = "LowestPrice"
        case ceilingPrice = "CeilingPrice"

        case picture1 = "Picture1"
        case picture2 = "Picture2"
        case picture3 = "Picture3"

        case picdescribe1 = "Picdescribe1"
        case picdescribe2 = "Picdescribe2"
        case picdescribe3 = "Picdescribe3"

        case serviceinfo = "Serviceinfo"
    }
    
    
    /// 將圖片與描述組合成 Array
    var images: [HotelImage] {
        var list = [HotelImage]()
        if !picture1.isEmpty { list.append(HotelImage(description: picdescribe1, url: picture1)) }
        if !picture2.isEmpty { list.append(HotelImage(description: picdescribe2, url: picture2)) }
        if !picture3.isEmpty { list.append(HotelImage(description: picdescribe3, url: picture3)) }
        return list
    }
    
    /// 將地址相關資訊封裝
    var addressInfo: Address {
        return Address(city: region ?? "",
                       town: town ?? "",
                       streetAddress: add ?? "",
                       zipCode: zipcode)
    }
    
    /// 有效參考價格；零或負值代表未提供，不參與價格篩選與排序。
    var referencePriceRange: ClosedRange<Int>? {
        let prices = [self.lowestPrice, self.ceilingPrice].filter { $0 > 0 }
        guard let lower = prices.min(), let upper = prices.max() else { return nil }
        return lower...upper
    }

    /// 顯示有效價格與參考提示；單邊缺值不補成零元。
    var priceDisplayText: String {
        guard let range = self.referencePriceRange else { return "未提供" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let lower = formatter.string(from: NSNumber(value: range.lowerBound)) ?? String(range.lowerBound)
        let upper = formatter.string(from: NSNumber(value: range.upperBound)) ?? String(range.upperBound)
        let amount: String
        if self.lowestPrice > 0 && self.ceilingPrice <= 0 {
            amount = "\(lower) 起"
        } else if self.lowestPrice <= 0 && self.ceilingPrice > 0 {
            amount = "最高 \(upper)"
        } else {
            amount = range.lowerBound == range.upperBound ? lower : "\(lower)–\(upper)"
        }
        return "NT$ \(amount)（僅供參考）"
    }

    /// 完整的地址字串 
    var fullAddress: String {
        return "\(addressInfo.city)\(addressInfo.town)\(addressInfo.streetAddress)"
    }
    
    /// 檢查此旅宿是否符合關鍵字（包含名稱、縣市、鄉鎮、地址）
    func matches(keyword: String) -> Bool {
        if keyword.isEmpty { return true }
        
        let fields = [name,
                      addressInfo.city,
                      addressInfo.town,
                      addressInfo.streetAddress]
        
        // 只要其中一個欄位包含關鍵字，就回傳 true
        return fields.contains { $0.localizedStandardContains(keyword) }
    }
}

/// 旅宿地址資訊
struct Address: Codable  {

    /// 縣市名稱
    let city: String

    /// 鄉鎮市區
    let town: String

    /// 街道門牌
    let streetAddress: String

    /// 郵遞區號
    let zipCode: String
}

/// 旅宿圖片資訊
struct HotelImage: Codable  {

    /// 圖片描述文字
    let description: String

    /// 圖片 URL
    let url: String
    
    // URL 字串轉成 URL 物件
    var imageURL: URL? {
        return URL(string: url)
    }
}

/// 旅宿類型定義
enum HotelClass: String, Codable  {
    /// 國際觀光旅館
    case international = "1"
    /// 一般觀光旅館
    case generalTourist = "2"
    /// 一般旅館
    case generalHotel = "3"
    /// 民宿
    case homestay = "4"
    /// 未提供
    case unknown = ""

    /// 類型中文說明
    var description: String {
        switch self {
        case .international: 
            return "國際觀光旅館"
        case .generalTourist: 
            return "一般觀光旅館"
        case .generalHotel: 
            return "一般旅館"
        case .homestay: 
            return "民宿"
        case .unknown:
            return "未提供資訊"
        }
    }
    
}
