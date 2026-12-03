import UIKit

enum HMCollectionsMapEntrance {
    case close

    static let description = "HMCollectionsMapEntrance"
}

/// 管理收藏地圖的全螢幕呈現與關閉；由收藏首頁持有。
@MainActor
final class HMCollectionsMapFlowController: HMBaseFlowController {
    private weak var mapViewController: CollectionsMapViewController?
    private var isClosing = false

    /// 使用當下收藏快照開啟地圖，避免重複呈現或疊在其他 modal 上。
    /// - Parameters:
    ///   - hotels: 目前收藏旅店。
    ///   - source: 開啟地圖的收藏頁面。
    func start(hotels: [Hotel], from source: UIViewController) {
        guard self.mapViewController == nil, !self.isClosing,
              source.viewIfLoaded?.window != nil,
              source.presentedViewController == nil,
              source.navigationController?.presentedViewController == nil,
              source.tabBarController?.presentedViewController == nil,
              !source.isBeingDismissed else { return }
        self.startWithViewController(vc: source)
        let controller = CollectionsMapViewController(viewModel: CollectionsMapViewModel(hotels: hotels))
        controller.flowDelegate = self
        controller.modalPresentationStyle = .fullScreen
        self.mapViewController = controller
        source.present(controller, animated: true)
    }

    /// 僅關閉此流程建立的地圖，保留收藏頁與原本的 Tab Bar 狀態。
    private func closeMap() {
        guard !self.isClosing, let controller = self.mapViewController,
              controller.presentingViewController != nil,
              !controller.isBeingPresented, !controller.isBeingDismissed else { return }
        self.isClosing = true
        controller.dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.mapViewController = nil
            self.stViewController = nil
            self.theNavigationController = nil
            self.isClosing = false
        }
    }
}

// MARK: - HMFlowControllerDelegate
extension HMCollectionsMapFlowController: HMFlowControllerDelegate {
    /// 接收收藏地圖的關閉事件。
    /// - Parameters:
    ///   - requestData: 型別化入口資料。
    ///   - vcClass: 來源頁面型別。
    func nextWithRequestData(requestData: [AnyHashable: Any], vcClass: AnyClass) {
        guard vcClass is CollectionsMapViewController.Type,
              let entrance = requestData[HMCollectionsMapEntrance.description] as? HMCollectionsMapEntrance else { return }
        switch entrance {
        case .close: self.closeMap()
        }
    }

    /// 此流程為 modal，返回根頁等同關閉地圖。
    func popToRoot() { self.closeMap() }

    /// 此流程為 modal，返回等同關閉地圖。
    func back() { self.closeMap() }

    /// 結束收藏地圖流程。
    func exit() { self.closeMap() }
}
