import UIKit
import MapKit

/// 操作列可觸發的動作類型，支援 `Hashable`
enum HMActionBarAction: Hashable {
    /// 排序操作（ex: 依距離、時間排序）
    case sort
    /// 捲動至列表或頁面最上方
    case scrollToTop
    /// 規劃或顯示路線
    case route
    /// 啟動導航
    case navigation
    /// 定位至使用者目前所在位置
    case userLocation
    /// 自訂動作識別字串，用於擴充未列舉的操作類型
    case custom(String)
}

struct HMActionBarMenuItem {
    var id: String
    var title: String
    var isSelected: Bool = false
}

@MainActor
protocol HMActionBarViewDelegate: AnyObject {
    /// 當操作列按鈕被直接觸發時回呼
    /// - Parameters:
    ///   - actionBar: 觸發事件的 `HMActionBarView` 實例
    ///   - action: 使用者觸發的操作類型
    ///   - sourceView: 觸發操作的來源視圖（可用於 iPad Popover 或選單定位）
    func onActionBarAction(_ actionBar: HMActionBarView, action: HMActionBarAction, sourceView: UIView)
    
    /// 當操作列展開的子選單項目被點選時回呼
    /// - Parameters:
    ///   - actionBar: 觸發事件的 `HMActionBarView` 實例
    ///   - action: 所屬的父層操作類型
    ///   - itemID: 被點選的子選單項目識別碼
    func onActionBarMenuAction(_ actionBar: HMActionBarView, action: HMActionBarAction, itemID: String)
}

extension HMActionBarViewDelegate {
    /// 無選單的頁面不需處理選單事件。
    func onActionBarMenuAction(_ actionBar: HMActionBarView, action: HMActionBarAction, itemID: String) {}
}

final class HMActionBarView: CustomView {
    @IBOutlet private weak var materialView: UIView!
    @IBOutlet private weak var stackView: UIStackView!
    
    weak var delegate: HMActionBarViewDelegate?
    private var items: [HMActionBarItem] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.setupAppearance()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.setupAppearance()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 56, height: self.items.isEmpty ? 0 : CGFloat(self.items.count) * 52 + 12)
    }

    /// 支援玻璃材質，最低版本使用系統模糊膠囊。
    private func setupAppearance() {
        self.backgroundColor = .clear
        let effectView = UIVisualEffectView()
        effectView.isUserInteractionEnabled = false
        effectView.translatesAutoresizingMaskIntoConstraints = false
        self.materialView.insertSubview(effectView, at: 0)
        NSLayoutConstraint.activate([
            effectView.topAnchor.constraint(equalTo: self.materialView.topAnchor),
            effectView.bottomAnchor.constraint(equalTo: self.materialView.bottomAnchor),
            effectView.leadingAnchor.constraint(equalTo: self.materialView.leadingAnchor),
            effectView.trailingAnchor.constraint(equalTo: self.materialView.trailingAnchor)
        ])
        if #available(iOS 26.0, *) {
            let effect = UIGlassEffect(style: .regular)
            effect.isInteractive = true
            effectView.effect = effect
            effectView.cornerConfiguration = .capsule()
        } else {
            effectView.effect = UIBlurEffect(style: .systemMaterial)
            effectView.layer.cornerRadius = 28
            effectView.clipsToBounds = true
        }
    }

    /// 同步項目順序與顯示狀態；相同操作集合沿用按鈕。
    func configure(with items: [HMActionBarItem]) {
        if self.items.map(\.action) != items.map(\.action) {
            self.stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for _ in items {
                let button = UIButton(type: .system)
                button.heightAnchor.constraint(equalToConstant: 52).isActive = true
                button.addTarget(self, action: #selector(self.buttonTapped(_:)), for: .touchUpInside)
                self.stackView.addArrangedSubview(button)
            }
        }
        
        self.items = items
        for (index, item) in items.enumerated() {
            guard let button = self.stackView.arrangedSubviews[index] as? UIButton else { continue }
            var configuration = UIButton.Configuration.plain()
            configuration.image = item.image
            configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
            configuration.showsActivityIndicator = item.isLoading
            button.configuration = configuration
            button.tintColor = item.tintColor
            button.tag = index
            button.isEnabled = item.isEnabled && !item.isLoading
            button.accessibilityLabel = item.title
            button.accessibilityValue = item.accessibilityValue
            button.accessibilityHint = item.accessibilityHint
            button.accessibilityIdentifier = item.accessibilityIdentifier
            button.menu = item.menuItems.isEmpty ? nil : UIMenu(title: item.title, children: item.menuItems.map { option in
                UIAction(title: option.title, state: option.isSelected ? .on : .off) { [weak self] _ in
                    guard let self else { return }
                    self.delegate?.onActionBarMenuAction(self, action: item.action, itemID: option.id)
                }
            })
            button.showsMenuAsPrimaryAction = !item.menuItems.isEmpty
        }
        self.isHidden = items.isEmpty
        self.invalidateIntrinsicContentSize()
    }

    /// 地圖頁共用定位與圖層操作
    func configureMap(mapType: MKMapType, showsAllFavorites: Bool = false, hasFavorites: Bool = true) {
        var items = [
            HMActionBarItem(action: .userLocation,
                            image: UIImage(named: "ic_my-location")?.withRenderingMode(.alwaysTemplate),
                            title: "我的位置"),
            HMActionBarItem(action: .custom("layers"),
                            image: UIImage(named: "ic_layers")?.withRenderingMode(.alwaysTemplate),
                            title: "圖層",
                            menuItems: [HMActionBarMenuItem(id: "standard",
                                                            title: "標準",
                                                            isSelected: mapType == .standard),
                                        
                                        HMActionBarMenuItem(id: "hybrid",
                                                            title: "混合",
                                                            isSelected: mapType == .hybrid)
                                       ])
        ]
        if showsAllFavorites {
            // 收藏地圖顯示
            items.append(HMActionBarItem(action: .custom("fit"),
                                         image: UIImage(named: "ic_fit-all")?.withRenderingMode(.alwaysTemplate),
                                         title: "顯示全部收藏",
                                         isEnabled: hasFavorites))
        }
        self.configure(with: items)
    }

    /// 回報一般按鈕操作及呈現 popover 所需的來源 view。
    @objc private func buttonTapped(_ sender: UIButton) {
        guard self.items.indices.contains(sender.tag) else { return }
        let item = self.items[sender.tag]
        guard item.menuItems.isEmpty else { return }
        self.delegate?.onActionBarAction(self, action: item.action, sourceView: sender)
    }
}
