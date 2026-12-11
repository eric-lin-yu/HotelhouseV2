import UIKit

@MainActor
enum HMKeyboardToolbar {
    /// 建立透明鍵盤工具列，沿用 UIKit target/action，不持有輸入框或頁面。
    /// - Parameters:
    ///   - target: 接收完成按鈕事件的物件。
    ///   - action: 完成按鈕要呼叫的方法。
    /// - Returns: 已配置尺寸，可直接指定給 inputAccessoryView 的工具列。
    static func make(target: AnyObject, action: Selector) -> UIToolbar {
        let toolbar = UIToolbar()
        let appearance = UIToolbarAppearance()
        appearance.configureWithTransparentBackground()
        toolbar.standardAppearance = appearance
        toolbar.scrollEdgeAppearance = appearance
        toolbar.compactAppearance = appearance
        toolbar.compactScrollEdgeAppearance = appearance
        toolbar.isTranslucent = true
        toolbar.isOpaque = false
        toolbar.backgroundColor = .clear
        let doneButton = UIBarButtonItem(title: "完成", style: .done, target: target, action: action)
        doneButton.accessibilityLabel = "完成輸入"
        toolbar.items = [UIBarButtonItem(systemItem: .flexibleSpace), doneButton]
        toolbar.sizeToFit()
        return toolbar
    }
}
