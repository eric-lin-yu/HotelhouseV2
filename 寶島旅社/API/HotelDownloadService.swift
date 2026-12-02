import Foundation
import ZIPFoundation

enum HotelDownloadError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)
    case missingJSON
    case invalidDataset
    case oversizedArchive

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "伺服器回應無效"
        case .httpStatus(let code): return "下載失敗（HTTP \(code)）"
        case .missingJSON: return "壓縮檔中找不到唯一的 HotelList.json"
        case .invalidDataset: return "旅宿資料格式或內容無效"
        case .oversizedArchive: return "旅宿資料檔案超過大小限制"
        }
    }
}

/// 所有下載、解壓、解析與磁碟寫入都在此 actor 執行，不阻塞主執行緒。
actor HotelDownloadService {
    struct Snapshot: Codable {
        let lastUpdateDate: String
        let hotels: [Hotel]
    }

    private var cacheURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("hotel_data.json")
    }

    func loadCache() -> Snapshot? {
        if let data = try? Data(contentsOf: cacheURL),
           let cache = try? JSONDecoder().decode(Snapshot.self, from: data),
           !cache.hotels.isEmpty {
            return cache
        }
        return nil
    }

    func loadLocal() throws -> Snapshot {
        if let cache = loadCache() { return cache }
        guard let url = Bundle.main.url(forResource: "HotelList", withExtension: "json") else {
            throw HotelDownloadError.missingJSON
        }
        return try decode(Data(contentsOf: url))
    }

    func download() async throws -> Snapshot {
        guard let url = URL(string: APIInfo.hotelList) else { throw APIError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        let (temporaryURL, response) = try await URLSession.shared.download(for: request)
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        guard let http = response as? HTTPURLResponse else {
            throw HotelDownloadError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw HotelDownloadError.httpStatus(http.statusCode)
        }
        // 來源可能以 HTTP 200 回傳 HTML 錯誤頁，不能只檢查狀態碼。
        guard http.mimeType?.lowercased() != "text/html" else {
            throw HotelDownloadError.invalidResponse
        }
        return try readArchive(at: temporaryURL)
    }

    func readArchive(at url: URL) throws -> Snapshot {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 50 * 1024 * 1024 else { throw HotelDownloadError.oversizedArchive }
        let archive = try Archive(url: url, accessMode: .read)
        // 只選指定檔名，不依 ZIP 排序，也不使用來源路徑寫入磁碟。
        let matches = archive.filter {
            $0.type == .file && ($0.path as NSString).lastPathComponent == "HotelList.json"
        }
        guard matches.count == 1, let entry = matches.first else {
            throw HotelDownloadError.missingJSON
        }
        let limit = 100 * 1024 * 1024
        guard entry.uncompressedSize <= UInt64(limit) else {
            throw HotelDownloadError.oversizedArchive
        }
        var json = Data()
        let checksum = try archive.extract(entry) { chunk in
            guard json.count <= limit - chunk.count else { throw HotelDownloadError.oversizedArchive }
            json.append(chunk)
        }
        guard checksum == entry.checksum else { throw HotelDownloadError.invalidDataset }
        return try decode(json)
    }

    func save(_ snapshot: Snapshot) throws {
        let data = try JSONEncoder().encode(snapshot)
        // 先完整寫入再替換，失敗時保留上一份可用快取。
        try data.write(to: cacheURL, options: .atomic)
    }

    private func decode(_ data: Data) throws -> Snapshot {
        let response = try JSONDecoder().decode(HotelListResponse.self, from: data)
        return Snapshot(lastUpdateDate: response.updateTime, hotels: try response.normalizedHotels())
    }
}
