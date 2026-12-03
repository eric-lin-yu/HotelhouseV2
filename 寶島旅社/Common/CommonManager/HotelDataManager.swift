import Foundation

enum VersionCheckResult {
    case upToDate
    case needUpdate(serverTime: String)
    case failure(Error)
}

enum HMHotelDataSource: String {
    case none = "尚未載入"
    case online = "每日網路資料"
    case offline = "離線資料"
    case staleCache = "網路快取（備援）"
    case bundled = "內建備援"
}

extension Notification.Name {
    static let hmHotelDataDidChange = Notification.Name("hmHotelDataDidChange")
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
    private var revision = 0
    private var removalTask: Task<Void, Error>?
    private(set) var dataSource: HMHotelDataSource = .none
    private var downloadTask: Task<HotelDownloadService.Snapshot, Error>?
    private var updateTask: Task<Bool, Error>?
    private var pendingSnapshot: HotelDownloadService.Snapshot?
    private var checkedSnapshotDate: Date?
    private let lastCheckKey = "last_data_check_timestamp"

    private init() {}

    /// 預設使用網路；只有使用者成功下載離線資料後才優先使用快取。
    func loadData() async throws {
        if let task = self.updateTask { _ = try await task.value; return }
        if let task = self.removalTask { try await task.value; return }
        let revision = self.revision
        if self.usesOfflineData, let cache = await self.service.loadCache() {
            guard revision == self.revision else { return }
            self.offlineUpdateDate = cache.lastUpdateDate
            self.offlineHotelCount = cache.hotels.count
            self.apply(cache, source: .offline)
            return
        }
        do {
            let snapshot = try await self.latestSnapshot()
            guard revision == self.revision else { return }
            self.apply(snapshot, source: .online)
        } catch {
            guard revision == self.revision else { return }
            if !self.allHotels.isEmpty { return }
            let (snapshot, source) = try await self.fallbackSnapshot()
            guard revision == self.revision else { return }
            self.apply(snapshot, source: source)
        }
    }

    /// 優先使用舊網路快取，缺少時才載入內建資料。
    /// - Returns: 備援資料及真實來源。
    private func fallbackSnapshot() async throws -> (HotelDownloadService.Snapshot, HMHotelDataSource) {
        if let cache = await self.service.loadDailyCache(todayOnly: false) { return (cache, .staleCache) }
        return (try await self.service.loadBundled(), .bundled)
    }

    /// 移除離線資料並切回網路資料；準備好替代資料後才刪除，失敗保留原狀。
    func removeOfflineData() async throws {
        if let task = self.removalTask { return try await task.value }
        if let task = self.updateTask { _ = try await task.value }
        if let task = self.removalTask { return try await task.value }
        self.revision += 1
        let task = Task { () throws -> Void in
            let replacement: (HotelDownloadService.Snapshot, HMHotelDataSource)
            do {
                replacement = (try await self.latestSnapshot(), .online)
            } catch {
                replacement = try await self.fallbackSnapshot()
            }
            try await self.service.removeOfflineCache()
            UserDefaults.standard.set(false, forKey: self.offlineModeKey)
            self.offlineUpdateDate = nil
            self.offlineHotelCount = 0
            self.apply(replacement.0, source: replacement.1)
        }
        self.removalTask = task
        defer { self.removalTask = nil }
        try await task.value
    }

    func refreshOfflineMetadata() async {
        let revision = self.revision
        let cache = usesOfflineData ? await service.loadCache() : nil
        guard revision == self.revision else { return }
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
        if let task = self.removalTask { try await task.value }
        if let updateTask { return try await updateTask.value }
        self.revision += 1
        let task = Task { () throws -> Bool in
            await refreshOfflineMetadata()
            let snapshot = try await latestSnapshot()
            let alreadyLatest = offlineHotelCount > 0 && snapshot.lastUpdateDate == offlineUpdateDate
            try await service.save(snapshot)
            // 只有使用者明確下載且寫入成功才啟用離線優先。
            UserDefaults.standard.set(true, forKey: offlineModeKey)
            offlineUpdateDate = snapshot.lastUpdateDate
            offlineHotelCount = snapshot.hotels.count
            self.apply(snapshot, source: .offline)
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

    /// 同步資料、日期與來源，通知已載入的畫面刷新。
    /// - Parameters:
    ///   - snapshot: 實際採用的資料。
    ///   - source: 資料來源。
    private func apply(_ snapshot: HotelDownloadService.Snapshot, source: HMHotelDataSource) {
        allHotels = snapshot.hotels
        lastUpdateDate = snapshot.lastUpdateDate
        self.dataSource = source
        NotificationCenter.default.post(name: .hmHotelDataDidChange, object: self)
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
