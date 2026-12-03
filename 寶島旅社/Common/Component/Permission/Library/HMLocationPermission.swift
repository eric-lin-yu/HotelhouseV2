//
//  SALocationPermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/16.
//

import CoreLocation

extension HMPermission {
    
    static var locationLibrary: HMLocationPermission {
        return HMLocationPermission.shared
    }
}

class HMLocationPermission: HMPermission, CLLocationManagerDelegate {
    
    static let shared = HMLocationPermission()
    
    private let locationManager = CLLocationManager()
    private var requestCompletions: [(Status) -> Void] = []

    override var kind: Kind {
        .location
    }
    
    override var status: Status {
        let auth = self.locationManager.authorizationStatus
        switch auth {
        case .authorizedAlways, .authorizedWhenInUse:
            return .authorized
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            return .notDetermined
        default:
            return .notSupported
        }
    }
    
    override func request(completion: @escaping (Status) -> Void) {
        guard self.status == .notDetermined else {
            completion(self.status)
            return
        }
        self.requestCompletions.append(completion)
        guard self.requestCompletions.count == 1 else { return }
        self.locationManager.delegate = self
        self.locationManager.requestWhenInUseAuthorization()
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus != .notDetermined {
            let completions = self.requestCompletions
            self.requestCompletions.removeAll()
            completions.forEach { $0(self.status) }
        }
    }
    
    /// 取得定位權限狀態
    func locationAuthorizationString() -> String {
        switch locationManager.authorizationStatus {
        case .authorizedAlways:
            return "永遠允許使用位置"
        case .authorizedWhenInUse:
            return "期間內允許使用位置"
        case .notDetermined:
            return "未授權使用位置"
        case .restricted:
            return "限制使用位置"
        case .denied:
            return "不允許使用位置"
        @unknown default:
            return ""
        }
    }
}
