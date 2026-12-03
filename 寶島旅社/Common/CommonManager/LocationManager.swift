//
//  LocationManager.swift
//  寶島旅社
//
//  Created by wistronits on 2023/10/2.
//  Copyright © 2023 Eric Lin. All rights reserved.
//

import CoreLocation
import UIKit

@MainActor
class LocationManager: NSObject, CLLocationManagerDelegate {
    static let shared = LocationManager()
    
    private let manager = CLLocationManager()
    private var locationCompletion: ((CLLocation) -> Void)?
    
    private override init() {
        super.init()
        
        self.manager.delegate = self
        self.manager.desiredAccuracy = kCLLocationAccuracyBest
        self.manager.activityType = .automotiveNavigation
    }
    
    /// 經統一權限入口授權後取得一次位置。
    /// - Parameter completion: 成功取得位置時的回呼。
    func getUserLocation(completion: @escaping (CLLocation) -> Void) {
        self.locationCompletion = completion
        
        HMPermissionHelper.automaticallyPermissionAuthorized(kind: .location) { [weak self] authorized in
            guard let self else { return }
            if authorized {
                self.manager.startUpdatingLocation()
            } else {
                self.locationCompletion = nil
            }
        }
    }
    
    // MARK: - CLLocationManagerDelegate
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last {
            self.locationCompletion?(location)
            self.locationCompletion = nil // 執行完後清空，避免重複執行
            manager.stopUpdatingLocation()
        }
    }
    
    /// 定位失敗時停止更新並釋放待處理回呼。
    /// - Parameters:
    ///   - manager: 定位服務。
    ///   - error: 定位失敗原因。
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        self.locationCompletion = nil
        manager.stopUpdatingLocation()
    }
}
