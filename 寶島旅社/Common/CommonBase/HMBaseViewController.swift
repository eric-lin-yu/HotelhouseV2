//
//  HMBaseViewController.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/4/21.
//

import SafariServices
import UIKit

enum HMBackgroundTheme {
    /// 白底漸層
    case saWhite
    /// 無背景
    case noneBackground
    
    var backgroundColor: UIColor {
        switch self {
        case .saWhite:
            return .saWhiteBackground
        case .noneBackground:
            return .clear
        }
    }
    
    var backgroundImage: UIImage? {
        switch self {
        case .saWhite, .noneBackground:
            return nil
        }
    }
}

class HMBaseViewController: UIViewController {
    
    private var notificationObservers: [NSObjectProtocol] = []
    private weak var tapToDismissKeyboardGesture: UITapGestureRecognizer?
    
    /// 需進行鍵盤避讓處理的目標 `UIScrollView`（弱引用以避免循環引用）。
    private weak var keyboardAvoidanceScrollView: UIScrollView?
    /// 紀錄 `UIScrollView` 在鍵盤彈起前的原始 `contentInset`。
    private var keyboardAvoidanceOriginalContentInset: UIEdgeInsets?
    /// 紀錄 `UIScrollView` 在鍵盤彈起前的原始 `verticalScrollIndicatorInsets`（垂直滾動條內邊距）。
    private var keyboardAvoidanceOriginalVerticalScrollIndicatorInsets: UIEdgeInsets?
    /// 鍵盤避讓時額外加在底部的邊距（預設為 12pt），確保輸入框與鍵盤之間保持適當間距。
    private var keyboardAvoidanceExtraBottomInset: CGFloat = 12
    /// 紀錄當前彈出鍵盤的 Frame（螢幕座標系）。
    private var keyboardAvoidanceKeyboardFrame: CGRect?
    /// 是否已啟用鍵盤避讓機制。
    private var isKeyboardAvoidanceEnabled = false
    
    /// 背景主題 imageView
    private weak var backgroundThemeView: UIView?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        HMNetworkMonitorManager.shared.addObserver(self)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationItem.backButtonDisplayMode = .minimal
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        self.syncNetworkStatusToast()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.dismissNetworkStatusToast()
    }
    
    deinit {
        HMNetworkMonitorManager.shared.removeObserver(self)
        self.removeAllNotificationObservers()
    }
}

// MARK: - Setup BackgroundTheme
extension HMBaseViewController {
    
    /// 設定頁面的背景主題
    /// 支援動態切換背景色，並自動處理 UITableView 的 backgroundView 邏輯
    /// - Parameter theme: 背景主題定義（包含顏色等資訊）
    func setBackgroundTheme(_ theme: HMBackgroundTheme = .saWhite) {
        self.backgroundThemeView?.removeFromSuperview()
        
        let backgroundView = UIImageView(frame: self.view.bounds)
        backgroundView.backgroundColor = theme.backgroundColor
        backgroundView.image = theme.backgroundImage
        backgroundView.contentMode = .scaleAspectFill
        backgroundView.clipsToBounds = true
        backgroundView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        
        // 若畫面裡有使用到 UITableView, 則將背景設定在 UITableView
        if let tableView = self.view.subviews.first(where: { $0 is UITableView }) as? UITableView {
            tableView.backgroundColor = .clear
            tableView.backgroundView = backgroundView
        } else {
            self.view.insertSubview(backgroundView, at: 0)
        }
        
        self.backgroundThemeView = backgroundView
    }
    
}

// MARK: - Setup Left Button
extension HMBaseViewController {
    /// 設定 Navigation Bar 左側標題
    /// - Parameter title: 標題內容
    func setupNavigationBackTitle(title: String = "") {
        self.navigationItem.backButtonTitle = title
    }
    
    /// 隱藏左側按鈕
    func setupNavigationLeftButtonHidden() {
        self.navigationItem.leftBarButtonItem = nil
        self.navigationItem.hidesBackButton = true
        self.navigationController?.navigationItem.backBarButtonItem?.isEnabled = false
    }
}

// MARK: - Setup Right Button

extension HMBaseViewController {
    
    /// 設定Navigation Bar右側ButtonItem
    /// - Parameters:
    ///   - image: UIImage?
    ///   - action: Selector
    func setupNavigationRightButton(with image: UIImage?, action: Selector) {
        let item = UIBarButtonItem(image: image, style: .plain, target: self, action: action)
        item.tintColor = .gray3E3E3E
        self.navigationItem.rightBarButtonItems = nil
        self.navigationItem.rightBarButtonItem = item
    }
  
    /// 設定Navigation Bar右側ButtonItem
    /// - Parameter items: [UIBarButtonItem]
    func setupNavigationRightButtons(items: [UIBarButtonItem]?) {
        self.navigationItem.rightBarButtonItems = items
    }
}

// MARK: - Toast
extension HMBaseViewController {
    
    /// 同步當前的網路狀態至 UI
    /// 用於頁面初始化（如 viewDidLoad）時，主動檢查一次目前的連線狀況
    private func syncNetworkStatusToast() {
        if HMNetworkMonitorManager.shared.isConnected {
            self.dismissNetworkStatusToast()
        } else {
            self.presentNetworkStatusToast()
        }
    }
    
    /// 顯示無網路 Toast Banner
    private func presentNetworkStatusToast() {
        guard let window = self.viewIfLoaded?.window else { return }
        HMToastManager.shared.showNetworkStatus(in: window)
    }
    
    /// 移除網路狀態的 Toast 提示
    /// 僅移除所在視窗的網路提示。
    private func dismissNetworkStatusToast() {
        guard let window = self.viewIfLoaded?.window else { return }
        HMToastManager.shared.dismissNetworkStatus(in: window)
    }
}

// MARK: - SANetworkMonitorObserver
extension HMBaseViewController: HMNetworkMonitorObserver {

    /// 網路狀態改變時同步 Toast。
    func networkMonitor(_ manager: HMNetworkMonitorManager, didUpdate isConnected: Bool) {
        if isConnected {
            self.dismissNetworkStatusToast()
        } else if self.viewIfLoaded?.window != nil {
            self.presentNetworkStatusToast()
        }
    }
}

// MARK: - Keyboard
extension HMBaseViewController {
    
    /// 啟用「點擊空白處收起鍵盤」功能
    /// - Parameter cancelsTouchesInView: 是否取消點擊位置原有的視圖事件（預設為 false，避免干擾 Button 點擊）
    func enableTapToDismissKeyboardOnBase(cancelsTouchesInView: Bool = false) {
        if let tapGesture = self.tapToDismissKeyboardGesture {
            tapGesture.cancelsTouchesInView = cancelsTouchesInView
            return
        }
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboardByTapOnBase))
        tapGesture.cancelsTouchesInView = cancelsTouchesInView
        self.view.addGestureRecognizer(tapGesture)
        self.tapToDismissKeyboardGesture = tapGesture
    }
    
    private func dismissKeyboardOnBase() {
        self.view.endEditing(true)
    }
    
    @objc private func dismissKeyboardByTapOnBase() {
        self.dismissKeyboardOnBase()
    }
    
    /// 啟用鍵盤避讓功能。
    /// - Parameters:
    ///   - scrollView: 需要避讓鍵盤的 ScrollView。
    ///   - extraBottomInset: 鍵盤與目前輸入框底部額外保留距離。
    func enableKeyboardAvoidanceOnBase(for scrollView: UIScrollView, extraBottomInset: CGFloat = 12) {
        self.keyboardAvoidanceScrollView = scrollView
        self.keyboardAvoidanceExtraBottomInset = extraBottomInset
        self.keyboardAvoidanceOriginalContentInset = scrollView.contentInset
        self.keyboardAvoidanceOriginalVerticalScrollIndicatorInsets = scrollView.verticalScrollIndicatorInsets
        guard self.isKeyboardAvoidanceEnabled == false else { return }
        
        self.isKeyboardAvoidanceEnabled = true
        self.observeNotification(name: UIResponder.keyboardWillShowNotification) { [weak self] notification in
            self?.keyboardWillChangeFrameOnBase(notification: notification)
        }
        self.observeNotification(name: UIResponder.keyboardWillChangeFrameNotification) { [weak self] notification in
            self?.keyboardWillChangeFrameOnBase(notification: notification)
        }
        self.observeNotification(name: UIResponder.keyboardWillHideNotification) { [weak self] notification in
            self?.keyboardWillHideOnBase(notification: notification)
        }
    }
    
    /// 鍵盤顯示期間，內容高度變更後重新確認目前輸入框是否仍在可視範圍。
    func refreshKeyboardAvoidanceOnBase() {
        DispatchQueue.main.async { [weak self] in
            guard let self,
                  let scrollView = self.keyboardAvoidanceScrollView,
                  let keyboardFrame = self.keyboardAvoidanceKeyboardFrame else { return }
            scrollView.layoutIfNeeded()
            self.scrollFirstResponderIntoVisibleArea(scrollView: scrollView, keyboardFrame: keyboardFrame)
        }
    }
    
    /// 鍵盤顯示或位置變更時更新 ScrollView inset。
    /// - Parameter notification: 鍵盤通知。
    private func keyboardWillChangeFrameOnBase(notification: Notification) {
        guard let scrollView = self.keyboardAvoidanceScrollView,
              let userInfo = notification.userInfo,
              let frameValue = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        
        let keyboardFrame = self.view.convert(frameValue.cgRectValue, from: nil)
        self.keyboardAvoidanceKeyboardFrame = keyboardFrame
        let keyboardOverlap = max(0, self.view.bounds.maxY - keyboardFrame.minY - self.view.safeAreaInsets.bottom)
        let originalContentInset = self.keyboardAvoidanceOriginalContentInset ?? scrollView.contentInset
        let originalVerticalScrollIndicatorInsets = self.keyboardAvoidanceOriginalVerticalScrollIndicatorInsets ?? scrollView.verticalScrollIndicatorInsets
        var contentInset = originalContentInset
        var verticalScrollIndicatorInsets = originalVerticalScrollIndicatorInsets
        contentInset.bottom = originalContentInset.bottom + keyboardOverlap + self.keyboardAvoidanceExtraBottomInset
        verticalScrollIndicatorInsets.bottom = originalVerticalScrollIndicatorInsets.bottom + keyboardOverlap + self.keyboardAvoidanceExtraBottomInset
        
        self.animateKeyboardChange(userInfo: userInfo) {
            scrollView.contentInset = contentInset
            scrollView.verticalScrollIndicatorInsets = verticalScrollIndicatorInsets
            self.scrollFirstResponderIntoVisibleArea(scrollView: scrollView,
                                                     keyboardFrame: keyboardFrame)
        }
    }
    
    /// 鍵盤隱藏時還原 ScrollView inset。
    /// - Parameter notification: 鍵盤通知。
    private func keyboardWillHideOnBase(notification: Notification) {
        guard let scrollView = self.keyboardAvoidanceScrollView else { return }
        self.keyboardAvoidanceKeyboardFrame = nil
        let userInfo = notification.userInfo ?? [:]
        let contentInset = self.keyboardAvoidanceOriginalContentInset ?? .zero
        let verticalScrollIndicatorInsets = self.keyboardAvoidanceOriginalVerticalScrollIndicatorInsets ?? .zero
        
        self.animateKeyboardChange(userInfo: userInfo) {
            scrollView.contentInset = contentInset
            scrollView.verticalScrollIndicatorInsets = verticalScrollIndicatorInsets
        }
    }
    
    /// 依鍵盤動畫參數執行畫面更新。
    /// - Parameters:
    ///   - userInfo: 鍵盤通知資料。
    ///   - animations: 動畫內容。
    private func animateKeyboardChange(userInfo: [AnyHashable: Any], animations: @escaping () -> Void) {
        let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0.25
        let curveRawValue = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? UInt(UIView.AnimationCurve.easeInOut.rawValue)
        let options = UIView.AnimationOptions(rawValue: curveRawValue << 16)
        UIView.animate(withDuration: duration,
                       delay: 0,
                       options: options,
                       animations: animations)
    }
    
    /// 若目前輸入框會被鍵盤遮住，將它捲動到可視範圍。
    /// - Parameters:
    ///   - scrollView: 需要捲動的 ScrollView。
    ///   - keyboardFrame: 鍵盤在頁面上的 frame。
    private func scrollFirstResponderIntoVisibleArea(scrollView: UIScrollView, keyboardFrame: CGRect) {
        guard let firstResponder = self.view.firstResponderOnBase,
              firstResponder.isDescendant(of: scrollView) else { return }
        
        // 多行筆記可能高於可視區域，應以游標而非整個 TextView 底部避讓。
        let responderRect: CGRect
        if let textView = firstResponder as? UITextView, let selection = textView.selectedTextRange {
            responderRect = textView.caretRect(for: selection.end)
        } else {
            responderRect = firstResponder.bounds
        }
        let responderFrame = firstResponder.convert(responderRect, to: self.view)
        let visibleMaxY = keyboardFrame.minY - self.keyboardAvoidanceExtraBottomInset
        guard responderFrame.maxY > visibleMaxY else { return }
        
        let targetOffsetY = scrollView.contentOffset.y + responderFrame.maxY - visibleMaxY
        let minOffsetY = -scrollView.adjustedContentInset.top
        let maxOffsetY = max(minOffsetY, scrollView.contentSize.height - scrollView.bounds.height + scrollView.adjustedContentInset.bottom)
        let offsetY = min(max(targetOffsetY, minOffsetY), maxOffsetY)
        scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: offsetY), animated: false)
    }
}

// MARK: - NotificationCenter
extension HMBaseViewController {
    
    /// 註冊通知監聽，並將其自動納入生命週期管理
    /// 透過內部陣列持有 observer，方便在銷毀時統一移除，避免記憶體洩漏
    /// - Parameters:
    ///   - name: 通知名稱
    ///   - object: 發送通知的物件來源
    ///   - queue: 回呼執行所在的序列（預設在 .main 主執行緒）
    ///   - block: 接收通知後執行的邏輯
    func observeNotification(name: Notification.Name,
                             object: Any? = nil,
                             queue: OperationQueue? = .main,
                             using block: @escaping (Notification) -> Void) {
        let observer = NotificationCenter.default.addObserver(forName: name,
                                                              object: object,
                                                              queue: queue,
                                                              using: block)
        // 將 observer 存入陣列，確保 block 閉包持有的 self 之後能被正確釋放
        self.notificationObservers.append(observer)
    }

    /// 移除所有已註冊的通知監聽器
    /// 通常在 deinit 或 viewWillDisappear 時呼叫，確保通知不會重複監聽
    func removeAllNotificationObservers() {
        self.notificationObservers.forEach { observer in
            NotificationCenter.default.removeObserver(observer)
        }
        self.notificationObservers.removeAll()
    }
}

// MARK: - Routing
extension HMBaseViewController {
    
    /// 開啟 Safari WebView
    /// - Parameter urlString: web URL
    func openSafariOnBase(urlString: String) {
        guard let url = URL(string: urlString) else {
            return
        }
        
        let safariViewController = SFSafariViewController(url: url)
        self.present(safariViewController, animated: true)
    }
}

// MARK: - Phone
extension HMBaseViewController {
    
    /// 確認後開啟系統撥號；電話缺漏或開啟失敗時顯示統一提示。
    /// - Parameters:
    ///   - name: 撥號對象的顯示名稱。
    ///   - phoneNumber: 原始電話字串，不依賴旅宿資料模型。
    func callPhoneOnBase(name: String, phoneNumber: String) {
        let phone = phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !phone.isEmpty, let url = URL(string: "tel:\(phone)") else {
            HMCommonAlertManager.showAlert(title: "通知",
                                           message: "電話資料不完整，無法撥打。",
                                           primaryButtonTitle: "關閉")
            return
        }
        
        HMCommonAlertManager.showAlert(title: "提醒您",
                                       message: "將外撥電話至 \(name)",
                                       primaryButtonTitle: "確定",
                                       secondaryButtonTitle: "取消",
                                       primaryButtonAction: { [weak self] in
            
            guard self != nil else { return }
            UIApplication.shared.open(url, options: [:]) { [weak self] success in
                guard !success else { return }
                Task { @MainActor [weak self] in
                    guard self?.viewIfLoaded?.window != nil else { return }
                    HMCommonAlertManager.showAlert(title: "通知",
                                                   message: "撥打失敗，請稍後再嘗試",
                                                   primaryButtonTitle: "關閉")
                }
            }
        })
    }
}
