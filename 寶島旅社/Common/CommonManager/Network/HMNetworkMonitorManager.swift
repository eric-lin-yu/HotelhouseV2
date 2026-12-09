//
//  SANetworkMonitor.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/18.
//

import Network
import UIKit

protocol HMNetworkMonitorObserver: AnyObject {
    /// 網路連線狀態改變。
    /// - Parameters:
    ///   - manager: 網路監測管理器。
    ///   - isConnected: 目前是否已連線。
    func networkMonitor(_ manager: HMNetworkMonitorManager, didUpdate isConnected: Bool)
}

// MARK: - SANetworkMonitor
final class HMNetworkMonitorManager {

    static let shared = HMNetworkMonitorManager()
    private init() {}

    private var monitor: NWPathMonitor?
    private var isMonitoring = false
    private let observers = NSHashTable<AnyObject>.weakObjects()

    /// 目前是否已連接至網路（預設 true，避免 App 啟動瞬間誤判）
    private(set) var isConnected: Bool = true

    /// 網路連接類型
    enum ConnectionType {
        case wifi
        case cellular
        case ethernet
        case unknown
    }

    private(set) var connectionType: ConnectionType = .unknown
}

// MARK: - Public
extension HMNetworkMonitorManager {

    /// 加入網路狀態觀察者。
    /// - Parameter observer: 接收網路狀態變更的物件。
    func addObserver(_ observer: HMNetworkMonitorObserver) {
        self.observers.add(observer)
    }

    /// 移除網路狀態觀察者。
    /// - Parameter observer: 不再接收網路狀態變更的物件。
    func removeObserver(_ observer: HMNetworkMonitorObserver) {
        self.observers.remove(observer)
    }

    func startMonitoring() {
        guard !self.isMonitoring else { return }

        self.monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "HMNetworkMonitor", qos: .userInteractive)
        self.monitor?.start(queue: queue)

        self.monitor?.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let wasConnected = self.isConnected
            self.isConnected = path.status == .satisfied
            self.connectionType = self.resolveConnectionType(from: path)
            
            // 只在狀態改變時才通知，避免重複觸發
            guard wasConnected != self.isConnected else { return }
            let isConnected = self.isConnected
            DispatchQueue.main.async {
                self.observers.allObjects
                    .compactMap { $0 as? HMNetworkMonitorObserver }
                    .forEach { $0.networkMonitor(self, didUpdate: isConnected) }
            }
        }

        self.isMonitoring = true
    }

    func stopMonitoring() {
        guard self.isMonitoring else { return }
        self.monitor?.cancel()
        self.monitor = nil
        self.isMonitoring = false
    }
}

// MARK: - Private
private extension HMNetworkMonitorManager {

    func resolveConnectionType(from path: NWPath) -> ConnectionType {
        if path.usesInterfaceType(.wifi)          { return .wifi }
        if path.usesInterfaceType(.cellular)      { return .cellular }
        if path.usesInterfaceType(.wiredEthernet) { return .ethernet }
        return .unknown
    }
}
