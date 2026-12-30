import Foundation

final class CollectionsTableViewCellModel: HMCommonCellModel {
    /// 對應的旅宿實體資料
    var hotel: Hotel?
    /// 評分顯示文字（例如星級符號或分數）
    var ratingText: String = ""
    /// 評分欄位的無障礙語音描述（VoiceOver）
    var ratingAccessibilityLabel: String = ""
    /// 筆記內容預覽文字
    var previewText: String = ""
    /// 標籤顯示字串（例如整理後的關鍵字或分類標籤）
    var tagsText: String = ""
    /// 是否已有筆記，用於區分新增與編輯入口的樣式。
    var hasNote: Bool = false
    /// 筆記區塊或項目主標題
    var noteTitle: String = ""
    /// 筆記區塊或項目副標題（例如更新時間或補充資訊）
    var noteSubtitle: String = ""
    /// 筆記區塊的無障礙語音描述（VoiceOver）
    var noteAccessibilityLabel: String = ""
    /// 更多操作／選單按鈕的無障礙語音描述（VoiceOver）
    var menuAccessibilityLabel: String = ""
    /// 使用者本機上傳或儲存的封面圖片檔案網址
    var localCoverURL: URL?
    /// 遠端伺服器提供的封面圖片網址字串
    var remoteCoverURL: String?
}
