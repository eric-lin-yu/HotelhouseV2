# 寶島旅社 V2 (Hotelhouse-V2)

[![Platform](https://img.shields.io/badge/Platform-iOS%2015.0%2B-blue.svg)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.10-orange.svg)](https://swift.org/)
[![SPM](https://img.shields.io/badge/SPM-compatible-brightgreen.svg)](https://swift.org/package-manager/)

### 📌 專案簡介
本專案為資策會結業作品「寶島旅社」的全面重構升級版。\
目標在於補齊前版功能不足之處，並導入實務開發中的 **MVVM 架構**、**Dependency Injection (DI)** 與 **Modern Swift Concurrency**，透過單元化重構與設計模式的實踐，大幅提升程式碼的可維護性、測試性與擴充性。

---

## ✨ 2.0.0 版本更新

本次更新以收藏管理與地圖操作體驗為主，完成介面翻新、新增收藏筆記，並重構共用 UI 元件與資料更新流程。

- **收藏頁面翻新**：整合搜尋、篩選、排序與旅宿分組，從收藏清單快速查看與編輯筆記。
- **新增收藏筆記頁**：記錄評分、心得、標籤、照片與住宿資訊，透過 Realm 儲存個人紀錄。
- **地圖搜尋優化**：新增搜尋半徑與結果筆數選單、橫向旅宿卡片及位置指示；在卡片上完成收藏、路線規劃與導航。
- **收藏地圖翻新**：以評分與筆記回顧收藏旅宿，整合篩選、顯示全部收藏及筆記／詳細資料入口。
- **設定頁翻新**：集中呈現權限狀態、版本與資料來源，提供離線資料下載管理及地圖偏好設定。
- **共用元件重構**：統一兩種地圖的工具列、旅宿卡片、動作按鈕與標記樣式，維持一致的操作體驗。

### Bug Fix 與操作細節

- 修正首次出現搜尋結果時，第一張旅宿卡片與地圖標記未同步選取的問題。
- 拖曳地圖時清除原有標記選取與路線，搜尋範圍內無資料時隱藏結果卡片與位置指示。
- 調整路線顯示範圍，讓完整路線落在工具列與卡片之間的可視區域。
- 地圖搜尋卡片支援收藏與取消收藏，筆記入口集中於收藏頁面。
- 統一卡片按鈕的白／綠／白配色與精簡文案，改善三顆按鈕時的文字換行問題。
- 統一從收藏清單與收藏地圖進入筆記頁時的白色背景。
- 強化搜尋摘要的邊框與陰影；iOS 26 起支援 Liquid Glass，舊版系統與減少透明度設定保留替代呈現。

---

## 🛠 技術棧與架構 (Tech Stack)
- **架構模式**: MVVM (Model-View-ViewModel) + Service Layer
- **非同步處理**: **Swift Concurrency (Async/Await)** - 全面取代嵌套閉包 (Closure)
- **資料持久化**: Realm Swift (執行緒安全封裝)
- **UI 佈局**: UIKit，搭配 Storyboard / XIB / 程式化佈局；地圖工具列、旅宿卡片與標記採共用元件。
- **效能優化**: 自定義 **NSCache** 圖片快取機制、**MainActor** 執行緒管理、**背景圖片解碼**
- **地圖服務**: MapKit / CoreLocation / Google Maps URL Schemes
- **相依性管理**: Swift Package Manager (SPM)

---

## 📖 資料來源
- 使用 [政府公開平台 - 旅館民宿-觀光資訊資料庫](https://data.gov.tw/dataset/7780) API。
- **動態更新**: 2025-12-19 已移除舊版靜態 JSON，全面恢復實時 API 串接。
- *備註: 現有 GIF 動圖僅供學術研究示意使用，後續將進行替換以避侵權。*

---

## 📱 功能模組說明

### 1. 首頁 (FrontPageViewController)
- **核心組件**: `UITableView` 搭配多樣化 `UITableViewCell`。
- **視覺體驗**: 整合 `SkeletonView` 處理非同步數據載入時的骨架屏效果。
- **搜尋功能**: 客製化導航列搜尋視圖，支援即時關鍵字篩選與分類切換。

### 2. 旅店介紹頁 (HotelDetailViewController)
- **多型 Cell 設計**: 使用 `enum` 區分內容，實現高度靈活的動態佈局：
  - 多圖輪播、電話/網頁外連、詳細設備描述、互動式地圖預覽。
- **渲染優化**: 導入 **Cross-fade 漸變動畫** 與 **Async Image Loading**，避免大尺寸圖片解碼造成的 UI 阻塞。

### 3. 地圖搜尋 (MapSearchViewController)

- **發現周圍旅宿**: 以地圖中心搜尋 500 公尺、1 公里或 3 公里內的旅宿，同時顯示結果筆數。
- **結果卡片**: 橫向瀏覽旅宿照片、名稱與距離，卡片位置與選取標記同步；無結果時隱藏卡片。
- **收藏與導航**: 在旅宿卡片上收藏／取消收藏、規劃路線，並開啟 Apple Maps 或 Google Maps 導航。
- **地圖工具**: 側邊工具列提供我的位置與標準／混合圖層切換。

### 4. 收藏頁面 (CollectionsViewController)

- **介面翻新**: 整合收藏搜尋、地區與標籤篩選，支援依最近收藏、評分或名稱排序。
- **資料分組**: 依城市分組呈現收藏旅宿，方便瀏覽與回顧。
- **筆記整合**: 從收藏清單進入筆記頁；收藏與筆記異動同步更新列表及地圖。

### 5. 收藏筆記 (HMHotelNoteViewController)

- **個人紀錄**: 支援評分、心得、標籤與住宿資訊，包含日期、費用、房型、晚數及同行者。
- **照片管理**: 支援照片預覽、排序與封面設定。
- **自動儲存**: 以 Realm 保存筆記，可從收藏清單或收藏地圖進入編輯。

### 6. 收藏地圖 (CollectionsMapViewController)

- **回顧收藏**: 透過篩選與群聚標記瀏覽收藏旅宿，在卡片中查看評分與筆記摘要。
- **快速操作**: 提供筆記、詳細資料入口，並可一鍵顯示全部收藏。
- **共用地圖元件**: 與搜尋頁共用工具列、卡片及標記；以愛心與筆圖示區分收藏及已有筆記的旅宿，選取時放大標記。

### 7. 設定

- **資訊與權限**: 顯示版本、資料來源、旅宿筆數、更新資訊及裝置權限狀態。
- **離線資料管理**: 支援下載、更新與移除離線旅宿資料。
- **地圖偏好**: 提供搜尋範圍等設定與還原預設值功能。

---

## 🚧 開發進度與 TODO
- [x] **套件移除**: 移除 Alamofire/SwiftyJSON，全面改用原生 `URLSession` 與 `Codable`。
- [x] **異步優化**: 導入 `async/await` 重構圖片載入與 API 請求邏輯。
- [x] **架構解耦**: 完成首頁、介紹頁、地圖頁之 MVVM 重構。
- [x] **快取機制**: 封裝 `UIImageView` 擴充，整合 `NSCache` 與背景圖片解碼。
- [x] **地圖優化**: 完成搜尋範圍選單、橫向結果卡片、標記同步與路線顯示調整。
- [x] **客製化 UI**: 替換使用 iOS26毛玻璃質感 TabBar。
- [x] **收藏模組**: 完成 MVVM 化、介面翻新與搜尋／篩選／排序整合。
- [x] **收藏地圖**: 完成介面翻新，與搜尋地圖共用工具列、卡片及標記元件。
- [ ] **搜尋功能優化**: 增加關鍵字提示、客製化排序結果功能
- [x] **筆記頁面**: 完成評分、心得、標籤、照片與住宿資訊，使用 Realm 儲存。
- [x] **收藏頁面**: 完成收藏清單、收藏地圖與筆記頁面整合。
- [x] **設定頁面**: 完成介面翻新、權限與資料資訊、離線資料管理及地圖偏好設定。
- [ ] **快取管理**: 提供手動清除快取功能。
- [ ] **圖檔替換**: 現行卡娜赫拉圖檔替換，避免侵權。
- [ ] **上架**。

---

## 📈 系統架構圖 (重構後)
```mermaid
graph LR
    %% 定義層級
    subgraph ViewLayer [視圖層]
        VC[ViewController]
        Cell[Custom Cell]
        MapV[Map Component]
    end

    subgraph ViewModelLayer [邏輯層]
        VM[ViewModel]
    end

    subgraph ServiceLayer [數據處理層]
        %% 直接在節點內標註職責，徹底解決文字位移問題
        Network["Networking Service <br/> (4a. 非同步請求)"]
        DB["Storage & Cache <br/> (4b. 持久化處理)"]
        LBS["Location Logic <br/> (4c. 地理運算)"]
    end

    subgraph DataProvider [資料來源]
        API[政府公開 API]
        Local[Realm DB]
    end

    %% 定義清晰的流向
    VC ----> VM
    VM -.->|Data Binding| VC
    VM ----> ServiceLayer

    %% 數據流向
    Network ===> API
    DB ===> Local
    LBS -.-> MapV
    
    %% 樣式設定
    style Network text-align:center
    style DB text-align:center
    style LBS text-align:center
```

---

## 👨‍💻 作者
**Eric Lin** - 致力於 Clean Code 與架構設計的實踐者。\
「從『功能實現』到『結構優化』，紀錄一段將結業作品重塑為專業專案的過程。」
