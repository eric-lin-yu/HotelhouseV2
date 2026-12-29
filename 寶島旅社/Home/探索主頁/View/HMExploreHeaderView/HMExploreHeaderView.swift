//
//  HMExploreHeaderView.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit

@MainActor
protocol HMExploreHeaderViewDelegate: AnyObject {
    func onSearchAction()
    func onFilterAction(_ action: HMExploreFilterAction)
}

final class HMExploreHeaderView: CustomView {
    @IBOutlet private weak var summaryButton: UIButton!
    @IBOutlet private weak var filterButton: UIButton!
    @IBOutlet private weak var priceButton: UIButton!
    @IBOutlet private weak var typeButton: UIButton!
    @IBOutlet private weak var clearButton: UIButton!
    @IBOutlet private weak var sortButton: UIButton!
    @IBOutlet private weak var countLabel: UILabel!
    @IBOutlet private weak var priceNoticeLabel: UILabel!
    weak var delegate: HMExploreHeaderViewDelegate?
    private var measuredWidth: CGFloat = 0
    private var displayModel: HMExploreHeaderModel?
    private let accent = UIColor.hexColor("3F5D4B")

    var isTypeMenuVisible: Bool { self.typeButton.isHeld }
    
    private var contentSizeTraitRegistration: UITraitChangeRegistration?

    override var intrinsicContentSize: CGSize {
        guard let content = self.subviews.first else { return super.intrinsicContentSize }
        let size = content.systemLayoutSizeFitting(
            CGSize(width: max(1, self.bounds.width), height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(size.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.countLabel.layer.cornerRadius = self.countLabel.bounds.height / 2
        if self.measuredWidth != self.bounds.width {
            self.measuredWidth = self.bounds.width
            self.invalidateIntrinsicContentSize()
        }
    }
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        self.setupTraitObservers()
    }

    private func setupTraitObservers() {
        // 僅在 Dynamic Type 字級變更時重新套用篩選條件顯示
        self.contentSizeTraitRegistration = self.registerForTraitChanges(
            [UITraitPreferredContentSizeCategory.self]
        ) { [weak self] (view: Self, previousTraitCollection: UITraitCollection) in
            guard let self,
                  previousTraitCollection.preferredContentSizeCategory != view.traitCollection.preferredContentSizeCategory,
                  let model = self.displayModel else {
                return
            }
            self.configure(filters: model)
        }
    }

    /// 套用上層提供的顯示資料；View 只建立 UIKit 控制與回報操作。
    func configure(filters model: HMExploreHeaderModel) {
        self.displayModel = model
        
        self.summaryButton.configuration?.title = model.summaryTitle
        self.summaryButton.configuration?.image = UIImage(named: "ic_search")
        self.summaryButton.accessibilityLabel = model.summaryAccessibilityLabel
        
        self.apply(model.filter, to: self.filterButton)
        self.apply(model.price, to: self.priceButton)
        self.apply(model.type, to: self.typeButton)
        self.apply(model.sort, to: self.sortButton)
        
        self.filterButton.configuration?.contentInsets.trailing = model.badgeText == nil ? 10 : 38
        
        self.countLabel.text = model.badgeText
        self.countLabel.isHidden = model.badgeText == nil
        self.countLabel.isAccessibilityElement = false
        
        self.clearButton.isHidden = !model.showsClearButton
        self.clearButton.configuration?.image = UIImage(named: "ic_close")
        self.clearButton.accessibilityLabel = "清除全部篩選"
        
        self.configureFont(self.summaryButton)
        self.configureFont(self.clearButton)
        
        self.priceNoticeLabel.font = UIFont.preferredFont(forTextStyle: .footnote)
        self.priceNoticeLabel.adjustsFontForContentSizeCategory = true
        self.priceNoticeLabel.text = model.priceNotice
        self.priceNoticeLabel.isHidden = model.priceNotice == nil
        self.invalidateIntrinsicContentSize()
    }

    /// 依顯示模型呈現文字、HMIcon、強調樣式及選單，不判斷篩選規則。
    private func apply(_ model: HMExploreHeaderModel.Button, to button: UIButton) {
        guard var configuration = button.configuration else { return }
        configuration.title = model.title
        let iconSize = CGSize(width: 14, height: 14)
        configuration.image = UIImage(named: model.imageName).map { image in
            UIGraphicsImageRenderer(size: iconSize).image { _ in
                image.draw(in: CGRect(origin: .zero, size: iconSize))
            }.withRenderingMode(.alwaysTemplate)
        }
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 6
        switch model.emphasis {
        case .normal:
            configuration.baseBackgroundColor = .white
            configuration.baseForegroundColor = .label
            configuration.background.strokeColor = .lightGray
        case .outlined:
            configuration.baseBackgroundColor = .white
            configuration.baseForegroundColor = self.accent
            configuration.background.strokeColor = self.accent
        case .filled:
            configuration.baseBackgroundColor = self.accent
            configuration.baseForegroundColor = .white
            configuration.background.strokeColor = self.accent
        }
        button.configuration = configuration
        button.accessibilityLabel = model.accessibilityLabel
        button.accessibilityTraits = model.emphasis == .normal ? .button : [.button, .selected]
        self.configureFont(button)
        let menu = model.menuItems.isEmpty ? nil : UIMenu(title: model.menuTitle, children: model.menuItems.map(self.makeAction))
        button.showsMenuAsPrimaryAction = menu != nil
        button.menu = menu
        if let menu {
            button.contextMenuInteraction?.updateVisibleMenu { _ in menu }
        }
    }

    /// 跟隨 Dynamic Type；固定排序保留簡稱，過長膠囊以尾端省略呈現。
    private func configureFont(_ button: UIButton) {
        let font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: 15))
        button.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = font
            return attributes
        }
        button.configuration?.titleLineBreakMode = .byTruncatingTail
    }

    /// 將顯示模型轉為選單項目；選取狀態由上層重新傳入，不在 View 內切換。
    private func makeAction(_ model: HMExploreHeaderModel.MenuItem) -> UIAction {
        var attributes: UIMenuElement.Attributes = model.isEnabled ? [] : [.disabled]
        if model.keepsPresented { attributes.insert(.keepsMenuPresented) }
        return UIAction(title: model.title, subtitle: model.subtitle, attributes: attributes,
                        state: model.isSelected ? .on : .off) { [weak self] _ in
            self?.delegate?.onFilterAction(model.action)
        }
    }

    /// 開啟完整篩選草稿。
    @IBAction private func filterTapped() {
        self.delegate?.onFilterAction(.showFilters)
    }

    /// 清除已套用篩選，保留搜尋與排序。
    @IBAction private func clearTapped() {
        self.delegate?.onFilterAction(.clear)
    }

    /// 點擊摘要重新搜尋。
    @IBAction private func searchTapped() {
        self.delegate?.onSearchAction()
    }
}
