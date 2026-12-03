//
//  SACommonCellModel.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/11.
//
import UIKit

enum HMInputComponentState {
    /// 正常狀態：未選取且無異常的預設樣式
    case normal
    
    /// 警示狀態：通常用於提醒使用者注意，但未到錯誤程度（如：密碼強度過低）
    case warning
    
    /// 錯誤狀態：輸入內容不合法或操作失敗（通常會顯示紅色邊框或錯誤文字）
    case error
    
    /// 禁用狀態：元件不可點擊且顏色變淡，用於流程未達成前的限制
    case disable
    
    /// 禁用且警示狀態：較特殊的複合狀態，通常用於限制操作同時標註該欄位有誤
    case disableAndWarning
    
    /// 聚焦狀態：使用者正在與該元件互動（如：TextField 取得第一響應者）
    case focus
}

/// Cell 右側 icon 類型。
enum HMCommonCellIconType: Equatable {
    /// 無 icon。
    case none
    /// 下拉 icon。
    case dropdown
    /// 關閉 icon。
    case closeIcon
    /// 日期 icon。
    case dateIcon
}

/// CellModel 通用參數
class HMCommonCellModel: NSObject {
    
    /// 圖片名稱
    var imageName: String = ""
    
    /// 右側 icon 類型。
    var iconType: HMCommonCellIconType = .none
    
    /// 標題
    var titleText: String = ""
    
    /// 標題是否必填。
    var isTitleRequired: Bool = false
    
    /// 標題右側圖示名稱。
    var titleIconName: String = ""
    
    /// 標題文字顏色，預設為 .gray3E3E3E
    var titleTextColor: UIColor = UIColor.gray3E3E3E
    
    /// 標題預設置左
    var titleTextAlignment: NSTextAlignment = .left
    
    /// 副標題
    var subTitleText: String = ""
    
    /// 副標題 AttributedString
    var subTitleAttributedText: NSAttributedString = NSAttributedString(string: "")
    
    /// 是否鎖定, 預設為 true
    var isEnabled: Bool = true
    
    /// 錯誤訊息
    var errorMessage: String = ""
    
    /// 輸入框狀態
    var state: HMInputComponentState = .normal
    
    /// 輸入框文字
    var text: String = ""
    
    /// 字數上限
    var maxLength: Int = 20
    
    /// 鍵盤樣式
    var keyboardType: UIKeyboardType = .default
    
    /// Placeholder
    var placeholderText: String = ""

    /// Cell 背景色。
    var backgroundColor: UIColor = .clear
}
