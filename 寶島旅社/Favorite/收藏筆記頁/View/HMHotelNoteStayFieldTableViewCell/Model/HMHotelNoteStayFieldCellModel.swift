//
//  HMHotelNoteStayFieldCellModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/8.
//  Copyright © 2026 Eric Lin. All rights reserved.
//
import UIKit

class HMHotelNoteStayFieldCellModel: HMCommonCellModel {
    /// 展開的欄位類型（預設為入住日期）
    var field: HMHotelNoteViewModelCellType = .date
    /// 欄位目前的文字顯示值或原始輸入字串
    var value: String = ""
    /// 欄位對應的日期值（適用於日期類欄位）
    var date: Date?
    /// 住宿晚數（適用於晚數類欄位）
    var nights: Int?
    /// 欄位驗證錯誤訊息；若為 `nil` 代表目前無錯誤
    var error: String?
    /// 住宿費用金額，以最小貨幣單位表示（例如新台幣元或外幣分），避免浮點數精度問題
    var costMinorUnits: Int?
}
