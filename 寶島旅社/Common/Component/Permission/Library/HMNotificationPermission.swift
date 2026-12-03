//
//  SANotificationPermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/16.
//

import UserNotifications

extension HMPermission {
    
    static var notificationLibrary: HMNotificationPermission {
        return HMNotificationPermission()
    }
}

class HMNotificationPermission: HMPermission {
    override var kind: Kind {
        .notification
    }
    
    override var status: Status {
        guard let authorizationStatus = fetchAuthorizationStatus() else { return .notDetermined }
        switch authorizationStatus {
        case .authorized:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        case .provisional:
            return .authorized
        case .ephemeral:
            return .authorized
        @unknown default:
            return .denied
        }
    }
    
    override func request(completion: @escaping (Status) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                completion(granted ? .authorized : .denied)
            }
        }
    }
    
    /// 取通知狀態
    /// - Returns: UNAuthorizationStatus
    private func fetchAuthorizationStatus() -> UNAuthorizationStatus? {
        var notificationSettings: UNNotificationSettings?
        let semaphore = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            UNUserNotificationCenter.current().getNotificationSettings { setttings in
                notificationSettings = setttings
                semaphore.signal()
            }
        }
        semaphore.wait()
        return notificationSettings?.authorizationStatus
    }
}
