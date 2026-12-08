import UIKit

/// 功能頁的 Alert 入口；優先序與呈現生命週期由底層統一處理。
@MainActor
final class HMCommonAlertManager {
    private(set) static var isShowingCheckVersionAlert = false
    private init() {}

    /// 多選單的選項資料；功能頁不需建立底層 Alert Action。
    struct Option {
        let title: String
        let style: UIAlertAction.Style
        let action: (() -> Void)?

        /// 建立選項與選取回呼。
        init(title: String, style: UIAlertAction.Style = .default, action: (() -> Void)? = nil) {
            self.title = title
            self.style = style
            self.action = action
        }
    }

    /// 顯示通知、確認或多選單；保留 iPad 錨點與未呈現回呼。
    /// onDismissWithoutAction 用於 WebKit 等必須完成回應的流程。
    static func showAlert(priority: HMAlertPriority = .medium,
                          title: String? = nil, message: String? = nil,
                          actions: [Option]? = nil,
                          primaryButtonTitle: String = "確定",
                          primaryButtonStyle: UIAlertAction.Style = .default,
                          secondaryButtonTitle: String? = nil,
                          secondaryButtonStyle: UIAlertAction.Style = .cancel,
                          primaryButtonAction: (() -> Void)? = nil,
                          secondaryButtonAction: (() -> Void)? = nil,
                          preferredStyle: UIAlertController.Style = .alert,
                          sourceView: UIView? = nil,
                          onDismissWithoutAction: (() -> Void)? = nil) {
        HMCommonAlertViewController.showAlert(priority: priority,
                                              title: title,
                                              message: message,
                                              actions: actions?.map { HMCommonAlertAction(title: $0.title, style: $0.style, action: $0.action) },
                                              primaryButtonTitle: primaryButtonTitle,
                                              primaryButtonStyle: primaryButtonStyle,
                                              secondaryButtonTitle: secondaryButtonTitle,
                                              secondaryButtonStyle: secondaryButtonStyle,
                                              primaryButtonAction: primaryButtonAction,
                                              secondaryButtonAction: secondaryButtonAction,
                                              preferredStyle: preferredStyle,
                                              sourceView: sourceView,
                                              onDismissWithoutAction: onDismissWithoutAction)
    }

    /// 顯示單欄文字輸入；取消不回傳，確認僅接受非空白文字。
    static func showTextInput(title: String, placeholder: String, onConfirm: @escaping (String) -> Void) {
        HMCommonAlertViewController.showTextInput(title: title, placeholder: placeholder, onConfirm: onConfirm)
    }

    /// 顯示連線失敗提示，不包含其他專案的錯誤碼。
    static func showNetworkError(action: (() -> Void)? = nil) {
        self.showAlert(priority: .disconnectionError, title: "暫時無法連線",
                       message: "請確認網路連線後再試一次。", primaryButtonAction: action)
    }

    /// 顯示一般錯誤；未提供內容時使用預設訊息。
    static func showError(title: String? = nil, message: String?,
                          priority: HMAlertPriority = .high, action: (() -> Void)? = nil) {
        let text = message?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.showAlert(priority: priority, title: title,
                       message: text?.isEmpty == false ? text : "系統忙碌中，請稍後再試。",
                       primaryButtonAction: action)
    }

    /// 關閉目前彈窗並在完成後回呼。
    static func dismissAlert(completion: (() -> Void)? = nil) {
        HMCommonAlertViewController.dismissAlert(completion: completion)
    }
}

// MARK: - 版本更新彈窗
extension HMCommonAlertManager {
    
    /// 顯示版本更新彈窗。
    /// - Parameters:
    ///   - isForceUpdate: 是否強制更新。
    ///   - completion: 非強制更新取消後的回呼。
    static func showCheckVersion(isForceUpdate: Bool, completion: (() -> Void)? = nil) {
        guard !self.isShowingCheckVersionAlert else { return }
        self.isShowingCheckVersionAlert = true
        
        if isForceUpdate {
            self.showAlert(priority: .high,
                           title: "有新版本, 是否前往更新?",
                           primaryButtonAction:  {
                self.openAppStore()
                self.isShowingCheckVersionAlert = false
            }, onDismissWithoutAction: { self.isShowingCheckVersionAlert = false })
        } else {
            self.showAlert(title: "有新版本, 是否前往更新?",
                           secondaryButtonTitle: "取消",
                           primaryButtonAction: {
                self.openAppStore()
                self.isShowingCheckVersionAlert = false
            }, secondaryButtonAction: {
                self.isShowingCheckVersionAlert = false
                completion?()
            }, onDismissWithoutAction: {
                self.isShowingCheckVersionAlert = false
                completion?()
            })
        }
    }
    
    /// 開啟既有 App Store 產品頁。
    private static func openAppStore() {
        guard let url = URL(string: "待上線後補上"),
              UIApplication.shared.canOpenURL(url) else {
            return
        }
        UIApplication.shared.open(url)
    }
}
