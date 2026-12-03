//
//  SAPermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/10.
//

import Foundation
import UIKit

class HMPermission: NSObject {
    
    @objc enum Status: Int {
        case authorized = 0
        case denied
        case notDetermined
        case notSupported
        case limited
    }

    @objc enum Kind: Int {
        case camera = 0
        case notification
        case location
        case micphone
        case photoLibrary
        case calendar
        
        var name: String {
            switch self {
            case .camera: 
                return "相機"
            case .notification: 
                return "通知"
            case .location: 
                return "位置"
            case .micphone:
                return "麥克風"
            case .photoLibrary:
                return "相簿"
            case .calendar:
                return "行事曆"
            }
        }
    }

    // MARK: - Properties to override
    var status: Status {
        .notSupported
    }
    
    var kind: Kind {
        preconditionFailure("Must override")
    }
    
    /// 授權狀態
    var authorized: Bool {
        status == .authorized
    }
    
    /// 被拒絕
    var denied: Bool {
        status == .denied
    }
    
    /// 未授權狀態
    var notDetermined: Bool {
        status == .notDetermined
    }

    func request(completion: @escaping (Status) -> Void) {
        completion(.notSupported)
    }

    /// 顯示權限Alert
    func showPermissionAlert(completion: (() -> Void)? = nil) {
        DispatchQueue.main.async {
            let (titleKey, messageKey) = self.getLozalizedKeys(kind: self.kind)
            
            
            HMCommonAlertViewController.showAlert(title: titleKey.isEmpty ? nil : titleKey,
                                                  message: messageKey,
                                                  secondaryButtonTitle: "取消",
                                                  primaryButtonAction: {
                self.openSettingPage()
            })
            completion?()
        }
    }
    
    /// 根據權限種類回傳對應的 NSLocalizedString Key
    private func getLozalizedKeys(kind: Kind) -> (title: String, message: String) {
        switch kind {
        case .location:
            return ("定位服務關閉", "去定位服務設定方式為'使用App期間'")
        case .camera:
            return ("", "若您要使用相機，請開啟權限設定")
        case .notification:
            // TODO: 文案待確認
            return ("通知服務關閉", "若您要使用通知功能，請開啟權限設定")
        case .micphone:
            return ("麥克風服務關閉", "前往設定開啟麥克風服務")
        case .photoLibrary:
            // TODO: 文案待確認
            return ("照片庫權限關閉", "若您要使用照片庫功能，請開啟權限設定")
        case .calendar:
            // TODO: 文案待確認
            return ("行事曆權限關閉", "若您要使用行事曆功能，請開啟權限設定")
        }
    }
    
    /// 前往設定
    private func openSettingPage() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }
        
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }
}
