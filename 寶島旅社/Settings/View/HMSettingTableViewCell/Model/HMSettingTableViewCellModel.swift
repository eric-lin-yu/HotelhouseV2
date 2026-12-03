//
//  HMSettingTableViewCellModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/9.
//

import UIKit

class HMSettingTableViewCellModel: HMCommonCellModel {
    /// 右側說明文字
    var rightText: String = ""
    /// 字體大小設定頁使用的固定範例字級，其他設定頁維持跟隨全域字體大小。
    var textSizeSettingTitleFontSize: CGFloat?
    /// Cell 樣式
    var cellStyle: SettingCellStyle = .arrow
}

enum SettingCellStyle {
    /// 標題 + 右側內容 + 箭頭
    case arrow
    /// 標題 + Switch
    case toggle(isOn: Bool)
    /// 標題 + 右側內容，無箭頭
    case info
    /// Powered by + 圖片
    case copyright
    /// 勾選
    case check(isSelected: Bool)
}
