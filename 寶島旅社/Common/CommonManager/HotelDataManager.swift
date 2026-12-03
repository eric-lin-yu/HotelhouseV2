import Foundation

enum VersionCheckResult {
    case upToDate
    case needUpdate(serverTime: String)
    case failure(Error)
}

@MainActor
final class HotelDataManager {
    static let shared = HotelDataManager()

    private(set) var allHotels: [Hotel] = []
    private(set) var lastUpdateDate = "尚未下載"
    var totalCount: Int { allHotels.count }

    private let offlineModeKey = "hotel_offline_download_enabled"
    var usesOfflineData: Bool { UserDefaults.standard.bool(forKey: offlineModeKey) }
    private(set) var offlineUpdateDate: String?
    private(set) var offlineHotelCount = 0

    /// 由 App 的呈現層處理下載提示；共用下載只發送一組開始／結束事件。
    var downloadLoadingDidChange: ((Bool) -> Void)?

    private let service = HotelDownloadService()
    private var localTask: Task<HotelDownloadService.Snapshot, Error>?
    private var downloadTask: Task<HotelDownloadService.Snapshot, Error>?
    private var updateTask: Task<Bool, Error>?
    private var pendingSnapshot: HotelDownloadService.Snapshot?
    private var checkedSnapshotDate: Date?
    private let lastCheckKey = "last_data_check_timestamp"

    private init() {}

    /// 預設使用網路；只有使用者成功下載離線資料後才優先使用快取。
    func loadData() async throws {
        if usesOfflineData, let cache = await service.loadCache() {
            offlineUpdateDate = cache.lastUpdateDate
            offlineHotelCount = cache.hotels.count
            apply(cache)
            return
        }
        do {
            apply(try await latestSnapshot())
        } catch {
            // 網路失敗時才讀磁碟快取或內建資料，不將備援視為已下載。
            if !allHotels.isEmpty { return }
            if localTask == nil {
                localTask = Task {
                    if let cache = await self.service.loadDailyCache(todayOnly: false) { return cache }
                    return try await self.service.loadLocal()
                }
            }
            guard let task = localTask else { throw error }
            defer { localTask = nil }
            let snapshot = try await task.value
            if allHotels.isEmpty { apply(snapshot) }
        }
    }

    func refreshOfflineMetadata() async {
        let cache = usesOfflineData ? await service.loadCache() : nil
        offlineUpdateDate = cache?.lastUpdateDate
        offlineHotelCount = cache?.hotels.count ?? 0
    }

    func checkVersion(completion: @escaping (VersionCheckResult) -> Void) {
        Task {
            do {
                await refreshOfflineMetadata()
                let snapshot = try await latestSnapshot()
                if snapshot.lastUpdateDate == offlineUpdateDate && offlineHotelCount > 0 {
                    completion(.upToDate)
                } else {
                    completion(.needUpdate(serverTime: snapshot.lastUpdateDate))
                }
            } catch {
                completion(.failure(error))
            }
        }
    }

    /// 回傳是否原本就已是最新；只有磁碟寫入成功才切換資料與回報成功。
    func updateToLatest() async throws -> Bool {
        if let updateTask { return try await updateTask.value }
        let task = Task { () throws -> Bool in
            await refreshOfflineMetadata()
            let snapshot = try await latestSnapshot()
            let alreadyLatest = offlineHotelCount > 0 && snapshot.lastUpdateDate == offlineUpdateDate
            try await service.save(snapshot)
            // 只有使用者明確下載且寫入成功才啟用離線優先。
            UserDefaults.standard.set(true, forKey: offlineModeKey)
            offlineUpdateDate = snapshot.lastUpdateDate
            offlineHotelCount = snapshot.hotels.count
            apply(snapshot)
            return alreadyLatest
        }
        updateTask = task
        defer { updateTask = nil }
        return try await task.value
    }

    /// 同日優先使用網路快取；共用同一個讀取／下載工作，避免多頁同時重複下載。
    /// - Returns: 今天取得的政府資料。
    private func latestSnapshot() async throws -> HotelDownloadService.Snapshot {
        if let pendingSnapshot = self.pendingSnapshot, let date = self.checkedSnapshotDate,
           Calendar.current.isDateInToday(date) {
            return pendingSnapshot
        }
        if let task = self.downloadTask { return try await task.value }
        let task = Task { () throws -> HotelDownloadService.Snapshot in
            defer { self.downloadTask = nil }
            if let cache = await self.service.loadDailyCache() {
                self.pendingSnapshot = cache
                self.checkedSnapshotDate = Date()
                self.markAsUpdatedNow()
                return cache
            }
            self.downloadLoadingDidChange?(true)
            defer { self.downloadLoadingDidChange?(false) }
            let snapshot = try await self.service.download()
            let downloadedAt = Date()
            // 磁碟不可寫時仍提供本次資料；下次啟動沒有有效快取便重新下載。
            try? await self.service.saveDailyCache(snapshot, downloadedAt: downloadedAt)
            self.pendingSnapshot = snapshot
            self.checkedSnapshotDate = downloadedAt
            self.markAsUpdatedNow()
            return snapshot
        }
        self.downloadTask = task
        return try await task.value
    }

    private func apply(_ snapshot: HotelDownloadService.Snapshot) {
        allHotels = snapshot.hotels
        lastUpdateDate = snapshot.lastUpdateDate
    }

    var isUpdatedToday: Bool {
        let timestamp = UserDefaults.standard.double(forKey: lastCheckKey)
        return Calendar.current.isDateInToday(Date(timeIntervalSince1970: timestamp))
    }

    func markAsUpdatedNow() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastCheckKey)
    }

    func resetUpdateCheck() {
        UserDefaults.standard.removeObject(forKey: lastCheckKey)
        pendingSnapshot = nil
        checkedSnapshotDate = nil
    }
}
