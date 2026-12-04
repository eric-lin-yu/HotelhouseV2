import UIKit

@MainActor
final class HMToastManager {
    static let shared = HMToastManager()
    // 容器與提示均不由 singleton 持有，頁面釋放時不保留離開的畫面。
    private let toastViews = NSMapTable<UIView, HMToastView>.weakToWeakObjects()
    private let networkViews = NSMapTable<UIWindow, HMToastView>.weakToWeakObjects()

    private init() {}

    /// 在指定容器顯示提示；未指定時僅使用唯一前景 Scene 的 key window。
    /// 同一容器的一般提示會取代舊提示，identifier 可用於主動關閉。
    func show(text: String, in containerView: UIView? = nil,
              position: HMToastPosition = .center, duration: TimeInterval? = 3,
              style: HMToastStyle = .normal, identifier: String? = nil) {
        guard let container = containerView ?? self.resolveWindow() else { return }
        self.show(configuration: HMToastConfiguration(text: text, position: position,
                  duration: duration, style: style), in: container, identifier: identifier)
    }

    /// 以完整設定顯示一般提示；重新建立外部約束以套用新位置。
    func show(configuration: HMToastConfiguration, in container: UIView, identifier: String? = nil) {
        self.dismiss(in: container, animated: false)
        let toast = self.present(configuration, in: container)
        toast.identifier = identifier
        self.toastViews.setObject(toast, forKey: container)
    }

    /// 僅關閉指定容器的一般提示，不影響網路狀態。
    func dismiss(in container: UIView, animated: Bool = true) {
        let toast = self.toastViews.object(forKey: container)
        self.toastViews.removeObject(forKey: container)
        toast?.dismiss(animated: animated)
    }

    /// 關閉具有指定識別碼的一般提示。
    func dismiss(identifier: String, animated: Bool = true) {
        for container in self.toastViews.keyEnumerator().allObjects.compactMap({ $0 as? UIView }) {
            if self.toastViews.object(forKey: container)?.identifier == identifier {
                self.dismiss(in: container, animated: animated)
            }
        }
    }

    /// 在指定視窗顯示獨立的常駐網路提示；重複通知不重新顯示或朗讀。
    func showNetworkStatus(in window: UIWindow? = nil) {
        guard let window = window ?? self.resolveWindow() else { return }
        if let existing = self.networkViews.object(forKey: window), existing.superview === window {
            window.bringSubviewToFront(existing)
            return
        }
        let toast = self.present(HMToastConfiguration(text: "未連接至網路",
                                position: .top, duration: nil, style: .networkError), in: window)
        self.networkViews.setObject(toast, forKey: window)
    }

    /// 移除網路狀態提示；指定視窗時只影響該視窗。
    func dismissNetworkStatus(in window: UIWindow? = nil) {
        let windows = window.map { [$0] }
            ?? self.networkViews.keyEnumerator().allObjects.compactMap { $0 as? UIWindow }
        for window in windows {
            self.networkViews.object(forKey: window)?.dismiss(animated: true)
            self.networkViews.removeObject(forKey: window)
        }
    }

    /// 避免多 Scene 時猜測訊息應出現的視窗。
    private func resolveWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        guard scenes.count == 1 else { return nil }
        return scenes.first?.windows.first { $0.isKeyWindow }
    }

    /// 建立提示並依容器的 Safe Area 限制寬度，提示本身不攔截觸控。
    private func present(_ configuration: HMToastConfiguration, in container: UIView) -> HMToastView {
        let toast = HMToastView()
        toast.configure(with: configuration)
        container.addSubview(toast)
        let safeArea = container.safeAreaLayoutGuide
        var constraints = [
            toast.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
            toast.widthAnchor.constraint(lessThanOrEqualTo: safeArea.widthAnchor, constant: -32)
        ]
        switch configuration.position {
        case .top:
            constraints += [
                toast.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 16),
                toast.widthAnchor.constraint(equalTo: safeArea.widthAnchor, constant: -32)
            ]
        case .center:
            constraints.append(toast.centerYAnchor.constraint(equalTo: safeArea.centerYAnchor))
        case .bottom:
            constraints.append(toast.bottomAnchor.constraint(equalTo: container.keyboardLayoutGuide.topAnchor, constant: -16))
        }
        NSLayoutConstraint.activate(constraints)
        container.layoutIfNeeded()
        toast.show(animated: !UIAccessibility.isReduceMotionEnabled)
        if container.window != nil {
            UIAccessibility.post(notification: .announcement, argument: configuration.text)
        }
        toast.scheduleDismiss(after: configuration.duration)
        return toast
    }
}
