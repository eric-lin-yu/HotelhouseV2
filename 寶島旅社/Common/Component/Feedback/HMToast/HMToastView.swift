//
//  HMToastView.swift
//  寶島旅社
//
//  Created by OpenAI Codex on 2026/4/25.
//

import UIKit

/// Toast 提示框的位置
enum HMToastPosition {
    /// 最上面
    case top
    /// 置中
    case center
    /// 最底下
    case bottom
}

enum HMToastStyle {
    /// 正常狀態
    case normal
    /// 成功狀態
    case success
    /// 失敗狀態
    case failure
    /// 無網路錯誤狀態
    case networkError
    /// 盾牌 Toast 樣式
    case shield
    
    /// 背景顏色
    var backgroundColor: UIColor {
        switch self {
        case .normal, .success, .shield:
            return .black000000.withAlphaComponent(0.7)
        case .failure, .networkError:
            return .redDF3636
        }
    }
    
    /// 文字顏色
    var textColor: UIColor {
        switch self {
        case .normal, .success, .shield:
            return .whiteFFFFFF
        case .failure, .networkError:
            return .redDF3636
        }
    }

    var iconName: String? {
        switch self {
        case .success:
            return "checkmark.circle.fill"
        case .shield:
            return "checkmark.shield.fill"
        case .failure:
            return "exclamationmark.circle.fill"
        case .normal, .networkError:
            return nil
        }
    }
}

struct HMToastConfiguration {
    /// 提示文字內容
    var text: String
    /// 顯示位置（預設為置中 .center)
    var position: HMToastPosition = .center
    /// 顯示持續時間（預設 3.0 秒），若設為 nil 則為常駐顯示
    var duration: TimeInterval? = 3.0
    /// Toast 的顯示 UI 狀態
    var style: HMToastStyle = .normal
    var cornerRadius: CGFloat = 20
    var fontSize: CGFloat = 15
    var verticalPadding: CGFloat = 12
}

final class HMToastView: UIView {
    
    var identifier: String?
    private var dismissTask: Task<Void, Never>?
    private var verticalConstraints: [NSLayoutConstraint] = []

    deinit { self.dismissTask?.cancel() }

    /// 自動消失任務隨提示釋放或手動關閉取消。
    func scheduleDismiss(after duration: TimeInterval?) {
        self.dismissTask?.cancel()
        guard let duration, duration.isFinite else { return }
        self.dismissTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(max(0, duration)))
            } catch { return }
            self?.dismiss(animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }

    private let stackView = UIStackView()
    private let textLabel = UILabel()
    private var iconImageView: UIImageView?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        self.setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - Public
extension HMToastView {
    
    /// 根據配置模型（Configuration）設定 Toast 的外觀
    /// - Parameter configuration: 包含所有視覺參數的配置物件
    func configure(with configuration: HMToastConfiguration) {
        self.backgroundColor = configuration.style.backgroundColor
        self.layer.cornerRadius = configuration.cornerRadius
        self.textLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: configuration.fontSize))
        self.verticalConstraints.forEach { $0.constant = configuration.verticalPadding }
        self.textLabel.text = configuration.text
        self.textLabel.textColor = configuration.style.textColor
        self.textLabel.textAlignment = .center
        self.configureIcon(with: configuration)
        
        self.layer.applyShadow(color: UIColor.black000000Alpha20,
                               alpha: 0.18,
                               x: 0,
                               y: 6,
                               blur: 12)
        
    }
    
    /// 顯示 Toast 視圖
    /// - Parameter animated: 是否使用動畫效果（0.2秒漸顯）
    func show(animated: Bool) {
        let animations = {
            self.alpha = 1
            self.transform = .identity
        }
        
        if animated {
            UIView.animate(withDuration: 0.2, animations: animations)
        } else {
            animations()
        }
    }
    
    /// 移除 Toast 視圖
    /// - Parameters:
    ///   - animated: 是否使用動畫效果
    ///   - completion: 動畫結束並移除視圖後的回呼閉包
    func dismiss(animated: Bool, completion: (() -> Void)? = nil) {
        self.dismissTask?.cancel()
        self.dismissTask = nil
        let animations = {
            self.alpha = 0
            self.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        }
        
        let finish: (Bool) -> Void = { _ in
            self.removeFromSuperview()
            completion?()
        }
        
        if animated {
            UIView.animate(withDuration: 0.2, animations: animations, completion: finish)
        } else {
            animations()
            finish(true)
        }
    }
}

// MARK: - Private
extension HMToastView {
    
    /// 建立文字與圖示排列，使用 Auto Layout 支援長文字。
    private func setupUI() {
        self.isUserInteractionEnabled = false
        self.textLabel.adjustsFontForContentSizeCategory = true
        self.alpha = 0
        self.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        self.translatesAutoresizingMaskIntoConstraints = false
        self.layer.masksToBounds = false
        
        self.stackView.axis = .horizontal
        self.stackView.alignment = .center
        self.stackView.distribution = .fill
        self.stackView.spacing = 5
        self.stackView.translatesAutoresizingMaskIntoConstraints = false
        
        self.textLabel.numberOfLines = 0
        self.textLabel.textAlignment = .center
        
        self.stackView.addArrangedSubview(self.textLabel)
        self.addSubview(self.stackView)
        
        self.verticalConstraints = [
            self.stackView.topAnchor.constraint(equalTo: self.topAnchor, constant: 12),
            self.bottomAnchor.constraint(equalTo: self.stackView.bottomAnchor, constant: 12)
        ]
        NSLayoutConstraint.activate(self.verticalConstraints + [
            self.stackView.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 20),
            self.trailingAnchor.constraint(equalTo: self.stackView.trailingAnchor, constant: 20),
        ])
    }
    
    /// 根據傳入的 Toast 設定圖示。
    /// - Parameter configuration: Toast 的配置物件，包含樣式與圖示名稱資訊。
    private func configureIcon(with configuration: HMToastConfiguration) {
        self.iconImageView?.removeFromSuperview()
        self.iconImageView = nil
        
        guard let iconName = configuration.style.iconName else {
            return
        }
        
        let iconImageView = UIImageView()
        iconImageView.backgroundColor = .clear
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = configuration.style.textColor
        iconImageView.isAccessibilityElement = false
        iconImageView.image = UIImage(systemName: iconName)
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.widthAnchor.constraint(equalToConstant: 24).isActive = true
        iconImageView.heightAnchor.constraint(equalToConstant: 24).isActive = true
        self.stackView.insertArrangedSubview(iconImageView, at: 0)
        self.iconImageView = iconImageView
    }
}
