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
    @IBOutlet private weak var sortButton: UIButton!
    @IBOutlet private weak var priceNoticeLabel: UILabel!
    weak var delegate: HMExploreHeaderViewDelegate?
    private var measuredWidth: CGFloat = 0

    override var intrinsicContentSize: CGSize {
        guard let content = self.subviews.first else { return super.intrinsicContentSize }
        let size = content.systemLayoutSizeFitting(
            CGSize(width: max(1, self.bounds.width), height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(size.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if self.measuredWidth != self.bounds.width {
            self.measuredWidth = self.bounds.width
            self.invalidateIntrinsicContentSize()
        }
    }

    /// 更新摘要、選取樣式與選單；保留膠囊列的水平捲動位置。
    func configure(filters model: HMExploreHeaderModel) {
        self.summaryButton.configuration?.title = "\(model.summary)　\(model.resultCount) 間 ›"
        self.summaryButton.configuration?.titleLineBreakMode = .byTruncatingTail
        self.summaryButton.accessibilityLabel = "\(model.summary)，\(model.resultCount) 間，重新搜尋"
        self.filterButton.configuration?.title = model.filterCount > 0 ? "篩選 (\(model.filterCount))" : "篩選"
        self.priceButton.configuration?.title = model.priceTitle
        self.sortButton.configuration?.title = model.criteria.sort == .recommended ? "排序" : model.criteria.sort.title

        self.setSelectedStyle(self.filterButton, selected: model.filterCount > 0)
        self.setSelectedStyle(self.priceButton, selected: model.criteria.filters.priceBucket != nil)
        self.setSelectedStyle(self.sortButton, selected: model.criteria.sort != .recommended)

        self.priceNoticeLabel.text = model.missingPriceCount > 0 ? "已隱藏 \(model.missingPriceCount) 間未提供價格" : nil
        self.priceNoticeLabel.isHidden = model.missingPriceCount == 0
        var sorts: [HMExploreSearchCriteria.Sort] = [.recommended, .priceAscending, .priceDescending]
        if model.canSortNearest { sorts.append(.nearest) }
        self.sortButton.showsMenuAsPrimaryAction = true
        self.sortButton.menu = UIMenu(children: sorts.map { sort in
            self.makeAction(title: sort.title, selected: model.criteria.sort == sort, action: .sort(sort))
        })
        self.invalidateIntrinsicContentSize()
    }

    /// 動態套用條件選取色；非選取樣式沿用 XIB 的白底與邊框。
    private func setSelectedStyle(_ button: UIButton, selected: Bool) {
        button.configuration?.baseBackgroundColor = selected ? .sageGreen : .white
        button.configuration?.baseForegroundColor = .label
        button.accessibilityTraits = selected ? [.button, .selected] : .button
    }

    /// 建立型別化選單事件，不在 View 內修改搜尋資料。
    private func makeAction(title: String, selected: Bool = false, action: HMExploreFilterAction) -> UIAction {
        UIAction(title: title, state: selected ? .on : .off) { [weak self] _ in
            self?.delegate?.onFilterAction(action)
        }
    }

    /// 開啟完整篩選草稿。
    @IBAction private func filterTapped() {
        self.delegate?.onFilterAction(.showFilters)
    }

    /// 價格快捷入口共用草稿面板，並定位到價格區塊。
    @IBAction private func priceTapped() {
        self.delegate?.onFilterAction(.showPrice)
    }

    /// 點擊摘要重新搜尋。
    @IBAction private func searchTapped() {
        self.delegate?.onSearchAction()
    }
}
