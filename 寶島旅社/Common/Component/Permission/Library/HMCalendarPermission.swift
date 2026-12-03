//
//  SACalendarPermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/27.
//

import EventKit

extension HMPermission {
    
    static var calendarLibrary: HMCalendarPermission {
        return HMCalendarPermission()
    }
}

class HMCalendarPermission: HMPermission {
    
    override var kind: Kind { .calendar }
    
    override var status: Status {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .authorized, .fullAccess:
            return .authorized
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            return .notDetermined
        case .writeOnly:
            return .limited
        @unknown default:
            return .notSupported
        }
    }
    
    override func request(completion: @escaping (Status) -> Void) {
        let store = EKEventStore()
        store.requestFullAccessToEvents { granted, _ in
            completion(granted ? .authorized : .denied)
        }
    }
    
    /// 取得行事曆權限的說明
    var calendarAuthorizationString: String {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .authorized, .fullAccess:
            return "允許使用行事曆"
        case .writeOnly:
            return "允許寫入行事曆"
        case .notDetermined:
            return "未授權使用行事曆"
        case .restricted:
            return "限制使用行事曆"
        case .denied:
            return "不允許使用行事曆"
        @unknown default:
            return ""
        }
    }
}
