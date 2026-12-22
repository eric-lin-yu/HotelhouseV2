//
//  HMExploreFilterOptionCell.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit

@MainActor
protocol HMExploreFilterOptionCellDelegate: AnyObject {
    func onOptionAction(dimension: HMExploreFilterDimension, index: Int)
}

/// 一個維度的自適應膠囊區；靜態容器與收藏開關由 XIB 維護。
final class HMExploreFilterOptionCell: UITableViewCell {
    @IBOutlet private weak var rowsStack: UIStackView!
    @IBOutlet private weak var savedRow: UIStackView!
    @IBOutlet private weak var savedCountLabel: UILabel!
    @IBOutlet private weak var savedSwitch: UISwitch!
    @IBOutlet private weak var footerLabel: UILabel!
    weak var delegate: HMExploreFilterOptionCellDelegate?
    private var dimension: HMExploreFilterDimension = .types
    private var buttons: [UIButton] = []
    private var buttonPool: [UIButton] = []
    private var rowPool: [UIStackView] = []
    private var measuredWidth: CGFloat = 0
    private var widthConstraints: [NSLayoutConstraint] = []

    /// 呈現一個維度的全部選項；收藏數量為會被隱藏的已收藏筆數。
    func configure(_ section: HMExploreFilterSection, footer: String?) {
        self.dimension = section.dimension
        self.measuredWidth = 0
        NSLayoutConstraint.deactivate(self.widthConstraints)
        self.widthConstraints = []
        self.buttons = []
        let isSaved = section.dimension == .saved
        self.savedRow.isHidden = !isSaved
        self.savedRow.axis = self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
        self.savedRow.alignment = self.savedRow.axis == .vertical ? .leading : .center
        self.rowsStack.isHidden = isSaved
        self.footerLabel.text = footer
        self.footerLabel.isHidden = footer == nil
        if isSaved, let row = section.rows.first {
            self.savedCountLabel.text = "已收藏 \(row.count) 間"
            self.savedSwitch.isOn = row.isSelected
            self.savedSwitch.isEnabled = row.isEnabled
            self.savedSwitch.accessibilityLabel = "隱藏已收藏，已收藏 \(row.count) 間"
            return
        }
        let nib = UINib(nibName: "HMSearchCapsuleButton", bundle: nil)
        let font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: 15))
        for (index, model) in section.rows.enumerated() {
            let button: UIButton
            if index < self.buttonPool.count {
                button = self.buttonPool[index]
            } else {
                guard let newButton = nib.instantiate(withOwner: nil).first as? UIButton else { continue }
                newButton.translatesAutoresizingMaskIntoConstraints = false
                newButton.constraints.filter { $0.firstAttribute == .height }.forEach { $0.isActive = false }
                newButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
                newButton.addTarget(self, action: #selector(self.optionTapped(_:)), for: .touchUpInside)
                self.buttonPool.append(newButton)
                button = newButton
            }
            button.tag = index
            button.configuration?.title = "\(model.title) \(model.count)"
            button.configuration?.titleLineBreakMode = .byTruncatingTail
            button.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var attributes = attributes
                attributes.font = font
                return attributes
            }
            button.configuration?.image = model.isSelected ? UIImage(systemName: "checkmark") : nil
            button.configuration?.imagePadding = 4
            button.configuration?.background.backgroundInsets = NSDirectionalEdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)
            button.configuration?.baseBackgroundColor = model.isSelected ? .sageGreen : .white
            button.isEnabled = model.isEnabled
            button.accessibilityLabel = "\(model.title)，\(model.count) 間"
            button.accessibilityTraits = model.isSelected ? [.button, .selected] : .button
            self.buttons.append(button)
        }
        self.arrangeButtons(width: self.contentView.bounds.width - 40)
    }

    override func systemLayoutSizeFitting(_ targetSize: CGSize,
                                         withHorizontalFittingPriority horizontalFittingPriority: UILayoutPriority,
                                         verticalFittingPriority: UILayoutPriority) -> CGSize {
        self.arrangeButtons(width: targetSize.width - 40)
        return super.systemLayoutSizeFitting(targetSize, withHorizontalFittingPriority: horizontalFittingPriority,
                                            verticalFittingPriority: verticalFittingPriority)
    }

    /// 量測膠囊自然寬度後換行，尾端保留空白；寬度改變時重新排列。
    private func arrangeButtons(width: CGFloat) {
        guard width > 0, abs(width - self.measuredWidth) > 0.5, !self.buttons.isEmpty else { return }
        self.measuredWidth = width
        NSLayoutConstraint.deactivate(self.widthConstraints)
        self.widthConstraints = []
        self.buttonPool.forEach { $0.removeFromSuperview() }
        self.rowPool.forEach { $0.isHidden = true }
        var row: UIStackView?
        var used: CGFloat = 0
        var rowIndex = 0
        for button in self.buttons {
            let size = button.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
            let itemWidth = min(width, ceil(size.width))
            if row == nil || used + 8 + itemWidth > width {
                let newRow: UIStackView
                if rowIndex < self.rowPool.count {
                    newRow = self.rowPool[rowIndex]
                } else {
                    newRow = UIStackView()
                    newRow.axis = .horizontal
                    newRow.spacing = 8
                    newRow.alignment = .center
                    self.rowsStack.addArrangedSubview(newRow)
                    self.rowPool.append(newRow)
                }
                newRow.isHidden = false
                rowIndex += 1
                row = newRow
                used = 0
            }
            row?.addArrangedSubview(button)
            let constraint = button.widthAnchor.constraint(equalToConstant: itemWidth)
            constraint.isActive = true
            self.widthConstraints.append(constraint)
            used += (used > 0 ? 8 : 0) + itemWidth
        }
    }

    /// 重用膠囊回報目前選項索引，不重複建立事件。
    @objc private func optionTapped(_ button: UIButton) {
        self.delegate?.onOptionAction(dimension: self.dimension, index: button.tag)
    }

    /// 收藏開關只回報事件，不自行修改資料。
    @IBAction private func savedChanged() {
        self.delegate?.onOptionAction(dimension: .saved, index: 0)
    }
}
