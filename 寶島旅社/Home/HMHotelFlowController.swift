import UIKit

/// 共用旅店流程的啟動來源。
enum HMHotelFlowSource {
    case list
    case explore(MapSearchViewController)
}

/// 旅店頁面回報的型別化導頁事件。
enum HMHotelEntrance {
    case details(Hotel)
    case location(Hotel)
    case website(Hotel)

    static let description = "HMHotelEntrance"
}

/// 每個入口頁持有自己的 Flow；不強引用來源頁面或明細頁。
@MainActor
final class HMHotelFlowController: HMBaseFlowController {
    private weak var explorationMap: MapSearchViewController?

    /// 從列表或探索地圖啟動共用流程。
    /// - Parameters:
    ///   - entrance: 初始導頁事件。
    ///   - source: 決定查看位置時新增地圖或返回探索地圖。
    ///   - viewController: 啟動頁面。
    func start(entrance: HMHotelEntrance, source: HMHotelFlowSource = .list, from viewController: UIViewController) {
        guard let navigation = viewController.navigationController,
              navigation.topViewController === viewController else { return }
        self.explorationMap = nil
        if case .explore(let map) = source { self.explorationMap = map }
        self.startWithViewController(vc: viewController)
        self.route(entrance)
    }

    /// 建立目的頁並注入資料；地圖來源回到原頁，避免重複地圖堆疊。
    /// - Parameter entrance: 欲執行的導頁事件。
    private func route(_ entrance: HMHotelEntrance) {
        switch entrance {
        case .details(let hotel):
            let controller = HotelDetailsViewController(
                viewModel: HotelDetailsViewModel(hotel: hotel),
                returnsToExplorationMap: self.explorationMap != nil
            )
            controller.flowDelegate = self
            self.pushHotelPage(controller)
        case .location(let hotel):
            if let map = self.explorationMap,
               let navigation = self.theNavigationController,
               navigation.viewControllers.contains(where: { $0 === map }) {
                map.focusOnHotel(hotel)
                navigation.popToViewController(map, animated: true)
            } else {
                self.pushHotelPage(MapSearchViewController(viewModel: MapSearchViewModel(entry: .hotel(hotel))))
            }
        case .website(let hotel):
            self.pushHotelPage(OpenWKWebViewController.make(urlString: hotel.website, title: hotel.name))
        }
    }

    /// 統一套用旅店子頁的返回標題及 Tab Bar 顯示規則。
    /// - Parameter controller: 目的頁面。
    private func pushHotelPage(_ controller: UIViewController) {
        self.currentVC?.navigationItem.backButtonDisplayMode = .minimal
        controller.hidesBottomBarWhenPushed = true
        self.push(vc: controller, animated: true)
    }
}

// MARK: - HMFlowControllerDelegate
extension HMHotelFlowController: HMFlowControllerDelegate {
    /// 僅接受目前旅店明細頁發出的型別化事件。
    /// - Parameters:
    ///   - requestData: 以 Entrance.description 為鍵的事件資料。
    ///   - vcClass: 來源頁面型別。
    func nextWithRequestData(requestData: [AnyHashable: Any], vcClass: AnyClass) {
        guard vcClass is HotelDetailsViewController.Type,
              self.currentVC is HotelDetailsViewController,
              let entrance = requestData[HMHotelEntrance.description] as? HMHotelEntrance else { return }
        switch entrance {
        case .location, .website: self.route(entrance)
        case .details: break
        }
    }

    /// 返回所屬分頁的根頁面。
    func popToRoot() { self.finishFlow(popToRootView: true) }

    /// 返回上一頁。
    func back() { self.pop(animated: true) }

    /// 返回流程的啟動頁。
    func exit() { self.finishFlow() }
}
