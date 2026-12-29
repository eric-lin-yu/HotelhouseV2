import UIKit

//
//  HMActionBarItem.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/9.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

/// 操作列按鈕項目的資料模型，用於設定按鈕外觀、互動狀態與下拉選單
struct HMActionBarItem {
    /// 按鈕對應的操作類型
    var action: HMActionBarAction
    
    /// 顯示圖示；優先使用 HMIcon 資源。
    var image: UIImage?
    
    /// 按鈕顯示的標題文字
    var title: String
    
    /// 按鈕是否可點擊啟用（預設為 `true`）
    var isEnabled: Bool = true
    
    /// 按鈕是否處於載入中狀態（預設為 `false`）
    var isLoading: Bool = false
    
    /// 圖示顏色，供頁面標示已選取的操作。
    var tintColor: UIColor = .label

    /// 操作提示與 UI 識別。
    var accessibilityHint: String? = nil
    var accessibilityIdentifier: String? = nil

    /// 無障礙輔助功能的目前狀態值（VoiceOver 朗讀用，預設為 `nil`）
    var accessibilityValue: String? = nil
    
    /// 點擊後展開的子選單項目列表（若為空陣列則直接觸發主操作）
    var menuItems: [HMActionBarMenuItem] = []
}
