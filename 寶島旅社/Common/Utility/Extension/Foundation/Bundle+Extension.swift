//
//  Bundle+Extension.swift
//  寶島旅社
//
//  Created by Eric Lin on 2022/10/14.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import Foundation

extension Bundle {
    static var messageCoreBundle: Bundle? {
        return Bundle(identifier: "com.ericlin.hotelBook")
    }
    
    /// 應用程式的主要版本號（Marketing Version），對應 `Info.plist` 中的 `CFBundleShortVersionString`。
    var shortVersion: String {
        if let text = self.infoDictionary?["CFBundleShortVersionString"] as? String {
            return text
        }
        return "777.0"
    }
    
    /// 應用程式的建置版本號（Build Number），對應 `Info.plist` 中的 `CFBundleVersion`。
    var buildVersion: String {
        if let text = self.infoDictionary?["CFBundleVersion"] as? String {
            return text
        }
        return "777.0"
    }
    
}
