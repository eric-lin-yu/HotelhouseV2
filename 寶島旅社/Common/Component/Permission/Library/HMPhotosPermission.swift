//
//  SAPhotosPermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/13.
//

import Photos

extension HMPermission {
    
    static var photoLibrary: HMPhotosPermission {
        return HMPhotosPermission()
    }
}

class HMPhotosPermission: HMPermission {
    
    /// 取得相簿權限的說明
    var photoAuthorizationString: String {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized:      
            return "允許使用相簿"
        case .limited:         
            return "允許使用部分相簿"
        case .notDetermined:   
            return "未授權使用相簿"
        case .restricted:      
            return "限制使用相簿"
        case .denied:          
            return "不允許使用相簿"
        @unknown default:      
            return ""
        }
    }
    
    override var kind: HMPermission.Kind {
        .photoLibrary
    }
    
    override var status: Status {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        case .restricted:
            return .denied
        case .limited:
            return .limited
        @unknown default:
            return .denied
        }
    }
    
    override func request(completion: @escaping (HMPermission.Status) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] _ in
            DispatchQueue.main.async {
                completion(self?.status ?? .denied)
            }
        }
    }
}
