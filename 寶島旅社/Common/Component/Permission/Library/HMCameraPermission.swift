//
//  SACameraPermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/16.
//

import AVFoundation

extension HMPermission {
    
    static var cameraLibrary: HMCameraPermission {
        return HMCameraPermission()
    }
}

class HMCameraPermission: HMPermission {
    
    override var kind: Kind {
        .camera
    }
    
    override var status: Status {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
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
        AVCaptureDevice.requestAccess(for: .video) { _ in
            DispatchQueue.main.async {
                completion(self.status)
            }
        }
    }
    
    /// 取得相機權限狀態
    func cameraAuthorizationString() -> String {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return "允許使用相機"
        case .denied:
            return "不允許使用相機"
        case .restricted:
            return "限制使用相機"
        case .notDetermined:
            return "未授權使用相機"
        @unknown default:
            return ""
        }
    }
}
