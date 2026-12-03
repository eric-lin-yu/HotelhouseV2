//
//  UINavigationController+Extension.swift
//  寶島旅社
//
//  Created by wistronits on 2025/12/22.
//  Copyright © 2025 Eric Lin. All rights reserved.
//

import UIKit

extension UINavigationController {
    
    /// iOS 18 使用透明導覽列；iOS 26 以上保留原生 Liquid Glass。
    func setupTransparentAppearance() {
        if #available(iOS 26.0, *) {
            self.setupDefaultAppearance()
            return
        }
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [.foregroundColor: UIColor.clear]
        
        self.navigationBar.standardAppearance = appearance
        self.navigationBar.scrollEdgeAppearance = appearance
        self.navigationBar.compactAppearance = appearance
    }
    
    /// 還原系統導覽列外觀；iOS 26 以上由系統提供 Liquid Glass，iOS 18 使用原生樣式。
    func setupDefaultAppearance() {
        // 使用全新的系統導覽列取得各狀態預設值，避免自訂背景阻擋玻璃效果。
        let systemBar = UINavigationBar()
        self.navigationBar.standardAppearance = systemBar.standardAppearance
        self.navigationBar.scrollEdgeAppearance = systemBar.scrollEdgeAppearance
        self.navigationBar.compactAppearance = systemBar.compactAppearance
        self.navigationBar.compactScrollEdgeAppearance = systemBar.compactScrollEdgeAppearance
        self.navigationBar.backgroundColor = nil
        self.navigationBar.barTintColor = nil
        self.navigationBar.tintColor = systemBar.tintColor
        self.navigationBar.titleTextAttributes = systemBar.titleTextAttributes
        self.navigationBar.isTranslucent = systemBar.isTranslucent
    }
}
