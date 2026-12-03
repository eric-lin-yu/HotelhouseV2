import UIKit

enum HMSettingsEntrance {
    case source, deviceSettings, download, map
}

@MainActor
final class HMSettingsFlowController: HMBaseFlowController {
    /// 從設定頁進入指定功能；系統設定使用 Apple 公開 URL。
    /// - Parameters:
    ///   - entrance: 目的功能。
    ///   - source: 發出操作的設定頁。
    func start(_ entrance: HMSettingsEntrance, from source: UIViewController) {
        guard source.navigationController?.topViewController === source else { return }
        self.startWithViewController(vc: source)
        let controller: UIViewController
        switch entrance {
        case .deviceSettings:
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
            return
        case .source:
            controller = OpenWKWebViewController.make(
                urlString: "https://data.gov.tw/dataset/7780", title: "政府資料開放平臺")
        case .download:
            controller = HMDownloadSettingsViewController(viewModel: HMDownloadSettingsViewModel(manager: .shared))
        case .map:
            controller = HMMapSettingsViewController(viewModel: HMMapSettingsViewModel(mapPreferences: .shared))
        }
        source.navigationItem.backButtonDisplayMode = .minimal
        controller.hidesBottomBarWhenPushed = true
        self.push(vc: controller, animated: true)
    }
}
