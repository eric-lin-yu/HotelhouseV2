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

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != self.traitCollection.preferredContentSizeCategory,
           let model = self.displayModel {
            self.configure(filters: model)
        }
    }

    /// 由已套用狀態更新膠囊與 facet，保持類型選單可連續勾選。
    func configure(filters model: HMExploreHeaderModel) {
        self.displayModel = model
        self.summaryButton.configuration?.title = "\(model.summary)　\(model.resultCount) 間 ›"
        self.summaryButton.accessibilityLabel = "\(model.summary)，\(model.resultCount) 間，重新搜尋"
        self.filterButton.configuration?.title = "篩選"
        self.filterButton.configuration?.contentInsets.trailing = model.filterCount > 0 ? 38 : 10
        self.filterButton.accessibilityLabel = model.filterCount > 0 ? "篩選，已套用 \(model.filterCount) 個維度" : "篩選"
        self.countLabel.text = "\(model.filterCount)"
        self.countLabel.isHidden = model.filterCount == 0
        self.countLabel.isAccessibilityElement = false
        self.priceButton.configuration?.title = model.priceTitle
        self.typeButton.configuration?.title = model.typeTitle
        self.sortButton.configuration?.title = model.criteria.sort.shortTitle
        self.sortButton.accessibilityLabel = "排序，\(model.criteria.sort.title)，選單"
        self.clearButton.isHidden = model.filterCount == 0
        self.clearButton.accessibilityLabel = "清除全部篩選"
        let priceSelection = model.criteria.filters.priceBucket.map { "已選 " + $0.title.replacingOccurrences(of: "–", with: " 到 ") } ?? "未選"
        self.priceButton.accessibilityLabel = "價格，\(priceSelection)，選單"
        self.typeButton.accessibilityLabel = "旅宿類型，\(model.criteria.filters.types.isEmpty ? "未選" : model.typeTitle)，多選選單"
        self.setStyle(self.filterButton, selected: model.filterCount > 0, filled: false)
        self.setStyle(self.priceButton, selected: model.criteria.filters.priceBucket != nil, filled: true)
        self.setStyle(self.typeButton, selected: !model.criteria.filters.types.isEmpty, filled: true)
        self.setStyle(self.sortButton, selected: model.criteria.sort != .recommended, filled: false)
        for button in [self.summaryButton, self.filterButton, self.priceButton, self.typeButton, self.sortButton, self.clearButton].compactMap({ $0 }) {
            self.configureFont(button)
        }
        self.priceNoticeLabel.font = UIFont.preferredFont(forTextStyle: .footnote)
        self.priceNoticeLabel.adjustsFontForContentSizeCategory = true
        self.priceNoticeLabel.text = model.missingPriceCount > 0 ? "已隱藏 \(model.missingPriceCount) 間未提供價格" : nil
        self.priceNoticeLabel.isHidden = model.missingPriceCount == 0

        self.priceButton.showsMenuAsPrimaryAction = true
        self.priceButton.menu = UIMenu(title: "每晚起價（僅供參考）", children: model.priceOptions.map { row in
            guard case .price(let bucket) = row.option else { return UIMenu() }
            return self.makeAction(title: row.title, subtitle: "\(row.count) 間",
                                   selected: row.isSelected, enabled: row.isEnabled,
                                   action: .price(bucket))
        })
        self.typeButton.showsMenuAsPrimaryAction = true
        let typeMenu = UIMenu(title: "旅宿類型（可複選）", children: model.typeOptions.map { row in
            guard case .type(let type) = row.option else { return UIMenu() }
            return self.makeAction(title: row.title, subtitle: "\(row.count) 間",
                                   selected: row.isSelected, enabled: row.isEnabled,
                                   keepsPresented: true, action: .type(type))
        })
        self.typeButton.menu = typeMenu
        self.typeButton.contextMenuInteraction?.updateVisibleMenu { _ in typeMenu }
        var sorts: [HMExploreSearchCriteria.Sort] = [.recommended, .priceAscending, .priceDescending]
        if model.canSortNearest { sorts.append(.nearest) }
        self.sortButton.showsMenuAsPrimaryAction = true
        self.sortButton.menu = UIMenu(children: sorts.map { sort in
            self.makeAction(title: sort.title, selected: model.criteria.sort == sort, action: .sort(sort))
        })
        self.invalidateIntrinsicContentSize()
    }

    /// 描邊入口與填色快捷條件採不同選取樣式。
    private func setStyle(_ button: UIButton, selected: Bool, filled: Bool) {
        button.configuration?.baseBackgroundColor = selected && filled ? self.accent : .white
        button.configuration?.baseForegroundColor = selected ? (filled ? .white : self.accent) : .label
        button.configuration?.background.strokeColor = selected ? self.accent : .lightGray
        button.accessibilityTraits = selected ? [.button, .selected] : .button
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

    /// 選單只回報型別化操作；類型選取後維持顯示並更新勾選。
    private func makeAction(title: String, subtitle: String? = nil, selected: Bool = false,
                            enabled: Bool = true, keepsPresented: Bool = false,
                            action: HMExploreFilterAction) -> UIAction {
        var attributes: UIMenuElement.Attributes = enabled ? [] : [.disabled]
        if keepsPresented { attributes.insert(.keepsMenuPresented) }
        return UIAction(title: title, subtitle: subtitle, attributes: attributes, state: selected ? .on : .off) { [weak self] item in
            if keepsPresented { item.state = item.state == .on ? .off : .on }
            self?.delegate?.onFilterAction(action)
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
