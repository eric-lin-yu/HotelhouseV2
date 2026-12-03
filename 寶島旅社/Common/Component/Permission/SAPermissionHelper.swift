//
//  SAPermissionHelper.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/10.
//

class SAPermissionHelper {
    
    /// 自動詢問權限：若拒絕跳 Alert，未決定則詢問，已授權則回傳 true
    class func automaticallyPermissionAuthorized(kind: HMPermission.Kind, completion: @escaping (_ isAuthorized: Bool) -> Void) {
        let permission: HMPermission
        switch kind {
        case .camera:
            permission = HMPermission.cameraLibrary
        case .location:
            permission = HMPermission.locationLibrary
        case .notification:
            permission = HMPermission.notificationLibrary
        case .micphone:
            permission = HMPermission.micphoneLibrary
        case .photoLibrary:
            permission = HMPermission.photoLibrary
        case .calendar:
            permission = HMPermission.calendarLibrary
        }
        
        switch permission.status {
        case .authorized, .limited:
            completion(true)
        case .denied:
            permission.showPermissionAlert {
                completion(false)
            }
        case .notDetermined:
            permission.request { status in
                completion(status == .authorized)
            }
        default:
            completion(false)
        }
    }
}
