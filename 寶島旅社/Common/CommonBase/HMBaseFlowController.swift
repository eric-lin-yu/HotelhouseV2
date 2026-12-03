//
//  HMBaseFlowController.swift
//  寶島旅社
//

import UIKit

@MainActor
protocol HMFlowControllerDelegate: AnyObject {
    /// 處理下一頁事件；具體 Flow 應以型別化 Entrance 封裝傳遞資料。
    /// - Parameters:
    ///   - requestData: 導頁參數。
    ///   - vcClass: 來源頁面的型別。
    func nextWithRequestData(requestData: [AnyHashable: Any], vcClass: AnyClass)

    /// 返回導覽容器的根頁面。
    func popToRoot()

    /// 返回上一頁。
    func back()

    /// 返回指定頁面。
    /// - Parameters:
    ///   - otherInfo: 返回時所需資料。
    ///   - vcClass: 目的頁面的型別。
    func popToPage(otherInfo: [AnyHashable: Any], vcClass: AnyClass)

    /// 通知上層結束流程。
    func exit()
}

extension HMFlowControllerDelegate {
    func back() {}
    func popToPage(otherInfo: [AnyHashable: Any], vcClass: AnyClass) {}
    func exit() {}
}

@MainActor
class HMBaseFlowController: NSObject {
    weak var stViewController: UIViewController?
    weak var theNavigationController: UINavigationController?
    weak var flowDelegate: (any HMFlowControllerDelegate)?

    /// 記錄啟動當下的頁面作為流程返回點。
    /// - Parameters:
    ///   - nav: 使用的導覽容器。
    ///   - object: 相容既有入口的資料；子類需在呼叫 super 前完成資料解析。
    func startWithNavigation(nav: UINavigationController, object: Any? = nil) {
        self.theNavigationController = nav
        self.stViewController = nav.topViewController
        nav.setupDefaultAppearance()
        self.startFlow()
    }

    /// 由頁面或容器啟動流程；一般頁面沒有導覽容器時仍可使用 present。
    /// - Parameters:
    ///   - vc: 來源頁面、NavigationController 或 MainTabBarController。
    ///   - object: 相容既有入口的資料；子類需在呼叫 super 前完成資料解析。
    func startWithViewController(vc: UIViewController, object: Any? = nil) {
        let source = (vc as? UITabBarController)?.selectedViewController ?? vc
        if let navigation = source as? UINavigationController {
            self.startWithNavigation(nav: navigation, object: object)
        } else {
            self.theNavigationController = source.navigationController
            self.stViewController = source
            self.theNavigationController?.setupDefaultAppearance()
            self.startFlow()
        }
    }

    /// 由具體 Flow 覆寫，建立 ViewModel、ViewController 並注入依賴及 delegate。
    func startFlow() {}
}

// MARK: - Navigation
extension HMBaseFlowController {
    var currentVC: UIViewController? {
        self.theNavigationController?.topViewController ?? self.stViewController
    }

    /// 推入頁面，亦支援空的導覽堆疊。
    /// - Parameters:
    ///   - vc: 目的頁面。
    ///   - animated: 是否播放動畫。
    ///   - releaseCurrent: 是否以目的頁面取代目前頂層頁面。
    func push(vc: UIViewController, animated: Bool, releaseCurrent: Bool = false) {
        guard let navigation = self.theNavigationController,
              !navigation.viewControllers.contains(where: { $0 === vc }) else { return }
        if releaseCurrent {
            var pages = navigation.viewControllers
            if !pages.isEmpty { pages.removeLast() }
            pages.append(vc)
            navigation.setViewControllers(pages, animated: animated)
        } else {
            navigation.pushViewController(vc, animated: animated)
        }
    }

    /// 推入頁面並於轉場結束後回呼；無動畫轉場時立即回呼。
    /// - Parameters:
    ///   - vc: 目的頁面。
    ///   - completion: 成功送出導頁後的完成回呼。
    func push(vc: UIViewController, completion: (() -> Void)? = nil) {
        guard let navigation = self.theNavigationController,
              !navigation.viewControllers.contains(where: { $0 === vc }) else { return }
        self.push(vc: vc, animated: true)
        self.completeTransition(in: navigation, completion: completion)
    }

    /// 返回上一頁；根頁面不會被移除。
    /// - Parameter animated: 是否播放動畫。
    func pop(animated: Bool) {
        self.theNavigationController?.popViewController(animated: animated)
    }

    /// 返回流程開始前的頁面或導覽根頁面，不會將容器本身作為 pop 目的地。
    /// 若起始頁已被取代或移出堆疊，則不執行返回。
    /// - Parameters:
    ///   - popToRootView: 是否返回整個導覽堆疊的根頁面。
    ///   - completion: 返回轉場完成後的回呼；已在目的頁時立即回呼。
    func finishFlow(popToRootView: Bool = false, completion: (() -> Void)? = nil) {
        guard let navigation = self.theNavigationController,
              let target = popToRootView ? navigation.viewControllers.first : self.stViewController,
              navigation.viewControllers.contains(where: { $0 === target }) else { return }
        if navigation.topViewController === target {
            completion?()
            return
        }
        navigation.popToViewController(target, animated: true)
        self.completeTransition(in: navigation, completion: completion)
    }

    /// 返回堆疊中第一個符合指定型別的頁面。
    /// - Parameter vcClass: 目的頁面型別。
    func popToPage(vcClass: AnyClass) {
        guard let navigation = self.theNavigationController,
              let target = navigation.viewControllers.first(where: { $0.isKind(of: vcClass) }) else { return }
        navigation.popToViewController(target, animated: true)
    }

    /// 從目前可見頁面呈現新頁面。
    /// - Parameters:
    ///   - vc: 欲呈現的頁面。
    ///   - animated: 是否播放動畫。
    func present(vc: UIViewController, animated: Bool) {
        guard var presenter = self.currentVC else { return }
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        guard presenter !== vc, vc.presentingViewController == nil,
              vc.parent == nil, !presenter.isBeingDismissed else { return }
        presenter.present(vc, animated: animated)
    }

    /// 透過 UIKit 轉場協調器執行完成回呼，不覆蓋既有 navigation delegate。
    /// - Parameters:
    ///   - navigation: 執行轉場的容器。
    ///   - completion: 轉場結束後執行的工作。
    private func completeTransition(in navigation: UINavigationController, completion: (() -> Void)?) {
        guard let completion else { return }
        if let coordinator = navigation.transitionCoordinator {
            let registered = coordinator.animate(alongsideTransition: nil) { context in
                if !context.isCancelled { completion() }
            }
            if !registered { completion() }
        } else {
            completion()
        }
    }
}
