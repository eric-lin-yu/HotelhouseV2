//
//  HMCommonAlertViewController.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/4/16.
//

import UIKit

/// 原生 Alert 的優先順序。
enum HMAlertPriority: Int {
    /// 低
    case low = 100
    /// 標準
    case medium = 200
    /// 高
    case high = 300
    /// 緊急
    case urgent = 400
    /// 系統逾時
    case expireTime = 500
    /// 系統逾時 API Fail
    case expireTimeError = 501
    /// 無網路錯誤彈窗
    case disconnectionError = 502
    
    /// 新的優先順序是否小於或等於目前優先順序。
    func isLessThanOrEqualTo(_ priority: HMAlertPriority) -> Bool {
        self.rawValue <= priority.rawValue
    }
}

struct HMCommonAlertAction {
    /// 按鈕標題。
    let title: String
    /// 按鈕樣式。
    let style: UIAlertAction.Style
    /// 相容舊呼叫參數；原生 Alert 依 style 決定文字色，不使用私有 KVC。
    let titleColor: UIColor?
    /// 按鈕事件。
    let action: (() -> Void)?
    
    /// 初始化 Alert 按鈕資料。
    /// - Parameters:
    ///   - title: 按鈕標題。
    ///   - style: 按鈕樣式。
    ///   - titleColor: 按鈕文字顏色。
    ///   - action: 按鈕事件。
    init(title: String,
         style: UIAlertAction.Style = .default,
         titleColor: UIColor? = nil,
         action: (() -> Void)? = nil) {
        self.title = title
        self.style = style
        self.titleColor = titleColor
        self.action = action
    }
}

/// 原生 UIAlertController 統一入口。
@MainActor
final class HMCommonAlertViewController {
    
    private static weak var currentAlertController: UIAlertController?
    private static var currentPriority: HMAlertPriority?
    
    private static var dismissalHandler: (() -> Void)?
    private static var requestID = 0
    private static var isReplacing = false

    private init() {}
    
    /// 顯示原生 Alert。
    /// - Parameters:
    ///   - priority: 彈窗優先順序，較低或相同優先序不會覆蓋目前彈窗。
    ///   - title: 標題。
    ///   - message: 內容。
    ///   - actions: 多按鈕情境使用，nil 時使用主按鈕與副按鈕參數建立按鈕。
    ///   - primaryButtonTitle: 主按鈕標題。
    ///   - primaryButtonStyle: 主按鈕樣式。
    ///   - secondaryButtonTitle: 副按鈕標題，nil 時顯示單按鈕 Alert。
    ///   - secondaryButtonStyle: 副按鈕樣式，預設為 .cancel。
    ///   - primaryButtonAction: 主按鈕事件。
    ///   - secondaryButtonAction: 副按鈕事件。
    ///   - preferredStyle: 提示窗或底部選單。
    ///   - sourceView: iPad 選單錨點；未提供時置中呈現。
    ///   - onDismissWithoutAction: 未呈現或遭取代時的回呼，用於完成 WebKit 等必要回應。
    static func showAlert(priority: HMAlertPriority = .medium,
                          title: String? = nil,
                          message: String? = nil,
                          actions: [HMCommonAlertAction]? = nil,
                          primaryButtonTitle: String = "確定",
                          primaryButtonStyle: UIAlertAction.Style = .default,
                          secondaryButtonTitle: String? = nil,
                          secondaryButtonStyle: UIAlertAction.Style = .cancel,
                          primaryButtonAction: (() -> Void)? = nil,
                          secondaryButtonAction: (() -> Void)? = nil,
                          preferredStyle: UIAlertController.Style = .alert,
                          sourceView: UIView? = nil,
                          onDismissWithoutAction: (() -> Void)? = nil) {
        let alertActions = actions ?? self.makeDefaultActions(primaryButtonTitle: primaryButtonTitle,
                                              primaryButtonStyle: primaryButtonStyle,
                                              secondaryButtonTitle: secondaryButtonTitle,
                                              secondaryButtonStyle: secondaryButtonStyle,
                                              primaryButtonAction: primaryButtonAction,
                                              secondaryButtonAction: secondaryButtonAction)
        
        self.enqueueAlert(priority: priority, title: title, message: message,
                          actions: alertActions, preferredStyle: preferredStyle,
                          sourceView: sourceView, onDismissWithoutAction: onDismissWithoutAction)
    }

    /// 顯示單欄文字輸入；確認回傳去除頭尾空白的非空文字，取消不回傳。
    static func showTextInput(title: String, placeholder: String, onConfirm: @escaping (String) -> Void) {
        var inputField: UITextField?
        let actions = self.makeDefaultActions(primaryButtonTitle: "確認", primaryButtonStyle: .default,
                                              secondaryButtonTitle: "取消", secondaryButtonStyle: .cancel,
                                              primaryButtonAction: {
            let text = inputField?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { return }
            onConfirm(text)
        }, secondaryButtonAction: nil)
        self.enqueueAlert(title: title, actions: actions, prepareAlert: { alert in
            alert.addTextField { field in
                field.placeholder = placeholder
                field.accessibilityLabel = placeholder
                inputField = field
            }
        })
    }

    /// 顯示未連線至網路 Alert。
    /// - Parameter confirmHandler: 確定按鈕事件。
    static func showNoNetworkAlertView(confirmHandler: (() -> Void)? = nil) {
        self.showAlert(priority: .disconnectionError,
                       title: "暫時無法連線",
                       message: "請確認網路連線後再試一次。",
                       primaryButtonAction: confirmHandler)
    }
    
    /// 關閉目前原生 Alert。
    /// - Parameter completion: 關閉完成事件。
    static func dismissAlert(completion: (() -> Void)? = nil) {
        DispatchQueue.main.async {
            self.requestID += 1
            self.isReplacing = false
            self.normalizeCurrentAlertStateIfNeeded()
            
            self.dismissCurrentAlertIfNeeded {
                completion?()
            }
        }
    }
}

// MARK: - Private
extension HMCommonAlertViewController {
    
    /// 共用優先序檢查與取代流程；呈現前的 UI 設定僅供內部文字輸入使用。
    private static func enqueueAlert(priority: HMAlertPriority = .medium,
                                     title: String? = nil,
                                     message: String? = nil,
                                     actions alertActions: [HMCommonAlertAction],
                                     preferredStyle: UIAlertController.Style = .alert,
                                     sourceView: UIView? = nil,
                                     onDismissWithoutAction: (() -> Void)? = nil,
                                     prepareAlert: ((UIAlertController) -> Void)? = nil) {
        DispatchQueue.main.async {
            self.normalizeCurrentAlertStateIfNeeded()
            
            if let currentPriority, priority.isLessThanOrEqualTo(currentPriority) {
                onDismissWithoutAction?()
                return
            }
            
            guard !alertActions.isEmpty,
                  alertActions.filter({ $0.style == .cancel }).count <= 1 else {
                onDismissWithoutAction?()
                return
            }
            self.requestID += 1
            let requestID = self.requestID
            self.isReplacing = true
            self.currentPriority = priority
            self.dismissCurrentAlertIfNeeded {
                guard requestID == self.requestID else { onDismissWithoutAction?(); return }
                self.isReplacing = false
                self.currentPriority = nil
                self.presentAlert(priority: priority,
                                  title: title,
                                  message: message,
                                  actions: alertActions, preferredStyle: preferredStyle, sourceView: sourceView,
                                  onDismissWithoutAction: onDismissWithoutAction, prepareAlert: prepareAlert)
            }
        }
    }
    
    /// 建立預設按鈕資料。
    /// - Parameters:
    ///   - primaryButtonTitle: 主按鈕標題。
    ///   - primaryButtonStyle: 主按鈕樣式。
    ///   - secondaryButtonTitle: 副按鈕標題。
    ///   - secondaryButtonStyle: 副按鈕樣式。
    ///   - primaryButtonAction: 主按鈕事件。
    ///   - secondaryButtonAction: 副按鈕事件。
    /// - Returns: Alert 按鈕資料列表。
    private static func makeDefaultActions(primaryButtonTitle: String,
                                           primaryButtonStyle: UIAlertAction.Style,
                                           secondaryButtonTitle: String?,
                                           secondaryButtonStyle: UIAlertAction.Style,
                                           primaryButtonAction: (() -> Void)?,
                                           secondaryButtonAction: (() -> Void)?) -> [HMCommonAlertAction] {
        var actions: [HMCommonAlertAction] = []
        if let secondaryButtonTitle {
            actions.append(HMCommonAlertAction(title: secondaryButtonTitle,
                                               style: secondaryButtonStyle,
                                               action: secondaryButtonAction))
        }
        actions.append(HMCommonAlertAction(title: primaryButtonTitle,
                                           style: primaryButtonStyle,
                                           action: primaryButtonAction))
        return actions
    }
    
    /// 呈現 Alert。
    /// - Parameters:
    ///   - priority: 彈窗優先順序。
    ///   - title: 標題。
    ///   - message: 內容。
    ///   - actions: 按鈕列表。
    private static func presentAlert(priority: HMAlertPriority,
                                     title: String? = nil,
                                     message: String? = nil,
                                     actions: [HMCommonAlertAction],
                                     preferredStyle: UIAlertController.Style, sourceView: UIView?,
                                     onDismissWithoutAction: (() -> Void)?,
                                     prepareAlert: ((UIAlertController) -> Void)?) {
        guard let target = self.presentationTarget(), !(target is UIAlertController),
              !target.isBeingDismissed, !target.isBeingPresented, !actions.isEmpty else {
            onDismissWithoutAction?()
            return
        }
        
        let alertTitle = title?.isEmpty == true ? nil : title
        let alertMessage = message?.isEmpty == true ? nil : message
        let alert = UIAlertController(title: alertTitle,
                                      message: alertMessage,
                                      preferredStyle: preferredStyle)
        
        actions.forEach { item in
            let alertAction = UIAlertAction(title: item.title, style: item.style) { [weak alert] _ in
                guard let alert else { return }
                self.dismissalHandler = nil
                self.clearCurrentAlert(alert)
                alert.dismiss(animated: true) { item.action?() }
            }
            alert.addAction(alertAction)
        }
        
        prepareAlert?(alert)

        if let popover = alert.popoverPresentationController {
            let anchor = sourceView?.window != nil ? sourceView! : target.view!
            popover.sourceView = anchor
            popover.sourceRect = sourceView?.window != nil ? anchor.bounds :
                CGRect(x: anchor.bounds.midX, y: anchor.bounds.midY, width: 1, height: 1)
            if sourceView == nil { popover.permittedArrowDirections = [] }
        }
        self.dismissalHandler = onDismissWithoutAction
        self.currentAlertController = alert
        self.currentPriority = priority
        target.present(alert, animated: true)
    }
    
    /// 關閉目前 Alert。
    /// - Parameter completion: 關閉完成事件。
    private static func dismissCurrentAlertIfNeeded(completion: @escaping () -> Void) {
        guard let alert = self.currentAlertController else {
            if !self.isReplacing { self.currentPriority = nil }
            completion()
            return
        }
        
        alert.dismiss(animated: false) {
            self.clearCurrentAlert(alert)
            completion()
        }
    }
    
    /// 清除目前 Alert 狀態。
    /// - Parameter alert: 要清除的 Alert。
    private static func clearCurrentAlert(_ alert: UIAlertController) {
        guard self.currentAlertController === alert else { return }
        let dismissed = self.dismissalHandler
        self.dismissalHandler = nil
        self.currentAlertController = nil
        dismissed?()
        if !self.isReplacing { self.currentPriority = nil }
    }
    
    /// 同步目前 Alert 狀態，避免 Alert 已消失但優先序殘留，導致後續無法顯示。
    private static func normalizeCurrentAlertStateIfNeeded() {
        guard !self.isReplacing else { return }
        guard let alert = self.currentAlertController else {
            self.currentPriority = nil
            return
        }
        
        if alert.presentingViewController == nil, alert.view.window == nil {
            self.clearCurrentAlert(alert)
        }
    }
}

extension HMCommonAlertViewController {
    /// 取得唯一前景場景的 key window 頂層頁面，避開鍵盤與其他系統視窗。
    /// - Returns: 可安全呈現 Alert 的頁面；場景不明確或尚未顯示時回傳 nil。
    private static func presentationTarget() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        guard scenes.count == 1,
              let window = scenes.first?.windows.first(where: { $0.isKeyWindow && !$0.isHidden }),
              var target = window.rootViewController else { return nil }
        while true {
            if let presented = target.presentedViewController {
                target = presented
            } else if let navigation = target as? UINavigationController, let visible = navigation.visibleViewController {
                target = visible
            } else if let tabs = target as? UITabBarController, let selected = tabs.selectedViewController {
                target = selected
            } else {
                return target.viewIfLoaded?.window != nil ? target : nil
            }
        }
    }
}
