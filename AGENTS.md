# AGENTS.md

## 適用範圍

- 本規範適用於寶島旅社專案後續新增與修改的程式碼，不追溯要求既有程式碼全面調整。
- 既有型別、檔名、API、singleton 與架構以相容及穩定為優先；不得為符合命名或風格而擴大修改。

## 協作與修改邊界

- 動手前確認既有實作、需求與可驗證的成功標準；技術細節不確定時查閱官方文件。
- 只修改需求涉及的內容，沿用現有元件，避免不必要的抽象、搬檔、重新命名或無關清理。
- 可逆的實作細節依專案慣例處理；涉及需求外行為、重大架構取捨或資料安全時先說明並確認。

## 命名與程式碼風格

- 新建立的自訂 UI、功能型別與對應檔名使用 `HM` 前綴，例如 `HMHotelViewController`、`HMHotelViewModel`。修改既有型別不強制改名。
- 型別使用 PascalCase，屬性與方法使用 camelCase，縮排為 4 個空白；成員存取明確使用 `self.`。
- 新 API 模型依功能放在既有 `API` 目錄，命名為 `HM{功能}Request`（Encodable）與 `HM{功能}Response`（Decodable）；ViewModel API 入口使用 `fetch{功能}`，集中在 `// MARK: - API`。
- View／Cell 的操作 delegate 方法使用 `on{操作}Action`；ViewModel 狀態更新使用 `set{事件}`，結果通知使用具體功能名稱搭配 `DidUpdate`、`DidSucceed` 或 `DidFail`。
- 新增或修改行為的方法補上 `///`，描述功能及適用的參數、回傳值、錯誤；初始化、生命週期及必要資料來源方法可省略。
- 使用 `extension` 與 `// MARK: -` 區分職責；不要使用 `private extension`，個別成員明確標示存取權限。

## 架構與 UI

- 沿用 UIKit／MVVM：ViewController 負責 UI、事件轉交與導頁；ViewModel 負責資料處理、篩選及狀態；View／Cell 負責呈現與事件回報。
- 新增外部依賴與上層已持有的資料透過初始化注入；不重複取得資料或維護平行狀態。Cell 不持有 ViewModel 或 Service。
- 一對一持續通知優先使用 delegate；一次性結果使用 async/await 或既有 callback。不要為套用規範引入本專案沒有的基底類別或 FlowController。
- 既有 XIB 畫面的靜態 UI 與 constraints 優先在 XIB 維護，確保 outlet 一致；程式化畫面維持單一 layout 來源。
- 表單型 TableView 頁面使用獨立的 `HM{功能}ViewModelCellType` 與 `HM{功能}ViewModelTableViewRowModel`；ViewModel 以 `buildViewModel` 建立 `contents`，由 `createViewModel` 配置各 Cell 的詳細顯示資料，並提供筆數、RowModel 與型別索引查詢。
- 此類表單使用 `UITableViewDataSource`／`UITableViewDelegate` extension，不另建 `setupDataSource` 或 diffable 流程；ViewModel 以 weak delegate 通知列插入、移除及局部更新。打字時同步 RowModel，不重新載入或替換輸入中的 Cell。既有其他頁面的 diffable 不追溯調整。
- 表格的 section 表頭優先透過 `viewForHeaderInSection` 提供並使用自適應高度，不在 ViewController 額外維護固定表頭。以 TableView 為主要內容的頁面直接配置其 layout，無特殊需求不額外呼叫 `setContentScrollView`。
- Cell 優先使用 Auto Layout 自適應高度；重用時只重置資料與顯示狀態，不重建 layout。
- 系統樣式或單純圖示按鈕直接使用 UIButton；避免用 imageEdgeInsets／titleEdgeInsets 拼接複雜版面。
- 新系統視覺效果須使用 availability 檢查並保留最低支援版本的替代呈現；互動控制需提供無障礙標籤。

## 非同步、資料與資源

- 新非同步流程優先使用 async/await，UI 更新在 MainActor；長時間工作管理 Task 生命週期與取消，避免循環持有。不新增 Combine 依賴。
- NotificationCenter 限系統事件或跨模組廣播，集中定義名稱並管理觀察生命週期。
- 網路與錯誤處理沿用現有服務；維持線上優先、使用者明確下載後的離線模式及備援資料契約，保留旅館 ID 與收藏資料相容性。
- 圖片與圖示資源集中於 Assets.xcassets；設定透過 build settings、Info.plist、xcconfig 或明確注入，不在 app 執行期間拼接 shell 命令。

## 驗證與交付

- 依變更範圍執行編譯、單檔診斷、相關測試或文件差異檢查；優先使用 Xcode 工具。
- 新增測試時使用 Swift Testing；UI 測試使用 XCUIAutomation。驗證應覆蓋實際行為，避免只複製實作。
- 回覆說明變更、實際檢查結果與尚未驗證項目，不將推演當作實機測試結果。
