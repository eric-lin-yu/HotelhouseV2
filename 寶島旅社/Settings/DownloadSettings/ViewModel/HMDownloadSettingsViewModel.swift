import UIKit

@MainActor
protocol HMDownloadSettingsViewModelDelegate: AnyObject {
    func setDownloadProcessing(_ isProcessing: Bool)
    func reloadData()
    func viewModelDidFail(_ error: Error)
    func offlineRemovalDidSucceed()
    func onDownloadSuccess(isAlreadyLatest: Bool)
}

@MainActor
final class HMDownloadSettingsViewModel {
    private(set) var contents: [(section: AboutViewSectionType, rows: [AboutViewRowModel])] = []
    weak var delegate: HMDownloadSettingsViewModelDelegate?
    private let manager: HotelDataManager
    private var refreshTask: Task<Void, Never>?
    private var operationTask: Task<Void, Never>?
    private var dataChangesTask: Task<Void, Never>?

    init(manager: HotelDataManager) {
        self.manager = manager
        self.buildViewModel()
        self.dataChangesTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .hmHotelDataDidChange) {
                guard !Task.isCancelled else { return }
                self?.self.buildViewModel()
                self?.self.delegate?.reloadData()
            }
        }
    }

    deinit {
        self.refreshTask?.cancel()
        self.dataChangesTask?.cancel()
        self.operationTask?.cancel()
    }

    /// 讀取離線檔案資訊，不觸發下載。
    func refresh() {
        self.buildViewModel()
        self.delegate?.reloadData()
        self.refreshTask?.cancel()
        self.refreshTask = Task { [weak self, manager = self.manager] in
            await manager.refreshOfflineMetadata()
            guard !Task.isCancelled, let self else { return }
            self.buildViewModel()
            self.delegate?.reloadData()
        }
    }

    /// 建立離線資料操作與資訊列。
    private func buildViewModel() {
        let manager = self.manager
            self.contents = [(.download, [
                AboutViewRowModel(type: .hotelCount, subtitle: "\(manager.offlineHotelCount) 間", isClickable: true),
                AboutViewRowModel(type: .downloadData, subtitle: self.isDownloading ? "處理中…" : "離線使用", isClickable: !self.isDownloading),
                AboutViewRowModel(type: .removeOfflineData, subtitle: "保留收藏與筆記",
                    isClickable: !self.isDownloading && manager.usesOfflineData)
            ])]
    }

    /// 離線檔案的更新日期與來源。
    var hotelDataDescription: String {
        let manager = self.manager
            let date = manager.offlineUpdateDate?.formatDateToYearMonthDay() ?? "尚未下載"
            let source = manager.usesOfflineData ? "已下載離線資料" : "尚未下載離線資料"
            return "更新日期：\(date)\n使用來源：\(source)"

    }

    private var isDownloading = false

    /// 移除離線檔案並更新畫面，操作期間阻擋重複下載或刪除。
    func removeOfflineData() {
        guard !self.isDownloading else { return }
        self.isDownloading = true
        self.buildViewModel()
        self.delegate?.reloadData()
        self.delegate?.setDownloadProcessing(true)
        self.operationTask = Task { [weak self, manager = self.manager] in
            defer {
                self?.isDownloading = false
                self?.buildViewModel()
                self?.delegate?.reloadData()
                self?.delegate?.setDownloadProcessing(false)
            }
            do {
                try await manager.removeOfflineData()
                guard !Task.isCancelled else { return }
                self?.delegate?.offlineRemovalDidSucceed()
            } catch {
                guard !Task.isCancelled else { return }
                self?.delegate?.viewModelDidFail(error)
            }
        }
    }

    /// 下載並保存離線資料，成功後由資料管理器通知其他畫面。
    func fetchLatestData() {
        guard !self.isDownloading else { return }
        self.isDownloading = true
        self.buildViewModel()
        self.delegate?.reloadData()
        self.delegate?.setDownloadProcessing(true)
        self.operationTask = Task { [weak self, manager = self.manager] in
            defer {
                self?.isDownloading = false
                self?.buildViewModel()
                self?.delegate?.reloadData()
                self?.delegate?.setDownloadProcessing(false)
            }
            do {
                let alreadyLatest = try await manager.updateToLatest()

                guard !Task.isCancelled else { return }
                self?.buildViewModel()
                self?.delegate?.reloadData()
                self?.delegate?.onDownloadSuccess(isAlreadyLatest: alreadyLatest)
            } catch {

                self?.buildViewModel()
                self?.delegate?.reloadData()
                guard !Task.isCancelled else { return }
                self?.delegate?.viewModelDidFail(error)
            }
        }
    }
}


// MARK: - TableView ViewModel Getter
extension HMDownloadSettingsViewModel {
    func numberOfSections() -> Int {
        return self.contents.count
    }
    
    func numberOfRows(in section: Int) -> Int {
        return self.contents[section].rows.count
    }
    
    func rowModel(at indexPath: IndexPath) -> AboutViewRowModel {
        return self.contents[indexPath.section].rows[indexPath.row]
    }
}

