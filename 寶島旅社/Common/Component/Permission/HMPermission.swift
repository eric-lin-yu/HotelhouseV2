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
                                                  primaryButtonTitle: "前往設定",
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
            return ("找不到你在哪裡 📍", "請到設定開啟定位服務，並選擇「使用App期間」，讓我們幫你找到身邊的旅宿！")
        case .camera:
            return ("鏡頭還在睡覺 📷", "開啟相機權限，馬上喚醒鏡頭，隨手捕捉每個精彩瞬間！")
        case .notification:
            return ("小鈴鐺被靜音了 🔔", "開啟通知權限，重要訊息第一時間通知你，再也不怕漏接！")
        case .micphone:
            return ("麥克風聽不到你 🎙️", "前往設定開啟麥克風權限，讓大家聽見你的聲音！")
        case .photoLibrary:
            return ("相簿大門鎖住了 🖼️", "開啟照片庫權限，就能挑選、分享你的美好回憶！")
        case .calendar:
            return ("行事曆還沒上線 📅", "開啟行事曆權限，重要行程幫你記得牢牢的，不再放鴿子！")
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
