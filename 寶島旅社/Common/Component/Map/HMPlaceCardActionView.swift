import UIKit

/// 卡片操作的語意，與顯示文字分離。
enum HMPlaceCardAction: Equatable {
    case favorite
    case note
    case route
    case details
    case navigation

    var title: String {
        switch self {
        case .favorite: return "收藏"
        case .note: return "筆記"
        case .route: return "路線"
        case .details: return "詳情"
        case .navigation: return "導航"
        }
    }

    var accessibilityTitle: String {
        switch self {
        case .route: return "路線規劃"
        case .details: return "詳細資料"
        default: return self.title
        }
    }

    var image: UIImage? {
        switch self {
        case .favorite: return UIImage(named: "ic_heart")?.withRenderingMode(.alwaysTemplate)
        case .note: return UIImage(named: "ic_edit")?.withRenderingMode(.alwaysTemplate)
        case .route: return UIImage(named: "ic_route")?.withRenderingMode(.alwaysTemplate)
        case .details: return UIImage(named: "ic_info-circle")?.withRenderingMode(.alwaysTemplate)
        case .navigation: return UIImage(named: "ic_navigate")?.withRenderingMode(.alwaysTemplate)
        }
    }
}

/// 操作插槽的顯示資料；文案可調整，事件仍由 action 識別。
struct HMPlaceCardActionModel {
    let action: HMPlaceCardAction
    let title: String
    let isSelected: Bool

    init(action: HMPlaceCardAction, title: String? = nil, isSelected: Bool = false) {
        self.action = action
        self.title = title ?? action.title
        self.isSelected = isSelected
    }
}

@MainActor
protocol HMPlaceCardActionViewDelegate: AnyObject {
    /// 回報操作與選單錨點，資料處理交由頁面負責。
    func onPlaceCardAction(_ action: HMPlaceCardAction, sourceView: UIView)
}

/// 按鈕及 constraints 由卡片 XIB 提供，僅更新操作內容與狀態。
final class HMPlaceCardActionView: UIStackView {
    weak var actionDelegate: HMPlaceCardActionViewDelegate?
    private var actions: [HMPlaceCardActionModel] = []

    /// 配置最多三個動作，按位置使用白、綠、白膠囊，沿用 XIB 字級與 layout。
    func configure(with actions: [HMPlaceCardActionModel]) {
        assert(actions.count <= 3, "卡片最多支援三個操作")
        self.actions = Array(actions.prefix(3))
        for (index, view) in self.arrangedSubviews.enumerated() {
            guard let button = view as? UIButton else { continue }
            button.removeTarget(self, action: #selector(self.onButtonAction(_:)), for: .touchUpInside)
            button.isHidden = !self.actions.indices.contains(index)
            guard self.actions.indices.contains(index) else { continue }
            let action = self.actions[index]
            button.tag = index
            button.configuration?.title = action.title
            button.configuration?.image = action.action == .favorite && action.isSelected
                ? UIImage(named: "ic_heart-filled")?.withRenderingMode(.alwaysTemplate)
                : action.action.image
            // 位置決定視覺層級；兩顆按鈕時仍維持白、綠。
            let isEmphasized = index == 1
            button.configuration?.baseBackgroundColor = isEmphasized ? .sageGreen : .white
            button.configuration?.background.strokeColor = isEmphasized ? .clear : .separator
            button.configuration?.background.strokeWidth = isEmphasized ? 0 : 0.5
            button.configuration?.showsActivityIndicator = false
            button.isEnabled = true
            button.accessibilityLabel = action.action == .note ? action.title : action.action.accessibilityTitle
            if action.action == .favorite {
                button.accessibilityLabel = action.isSelected ? "取消收藏" : "收藏"
            }
            button.accessibilityValue = action.isSelected ? "已收藏" : nil
            button.addTarget(self, action: #selector(self.onButtonAction(_:)), for: .touchUpInside)
        }
        self.isHidden = self.actions.isEmpty
    }

    /// 局部更新路線動作；載入期間保留其他卡片操作。
    func updateRoute(isLoading: Bool, hasRoute: Bool) {
        guard let index = self.actions.firstIndex(where: { $0.action == .route }),
              let button = self.arrangedSubviews[index] as? UIButton else { return }
        let title = hasRoute ? "清除" : HMPlaceCardAction.route.title
        button.configuration?.title = title
        button.configuration?.showsActivityIndicator = isLoading
        button.isEnabled = !isLoading
        button.accessibilityLabel = hasRoute ? "清除路線" : HMPlaceCardAction.route.accessibilityTitle
        button.accessibilityValue = isLoading ? "規劃中" : nil
    }

    /// 轉交有效按鈕操作。
    @objc private func onButtonAction(_ sender: UIButton) {
        guard self.actions.indices.contains(sender.tag), sender.isEnabled else { return }
        self.actionDelegate?.onPlaceCardAction(self.actions[sender.tag].action, sourceView: sender)
    }
}
