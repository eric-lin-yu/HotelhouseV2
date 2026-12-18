//
//  HMExploreFilterOptionCell.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit

final class HMExploreFilterOptionCell: UITableViewCell {
    @IBOutlet private weak var optionButton: UIButton!

    /// 顯示選項及筆數；零筆選項呈灰階，已選條件仍可取消。
    func configure(_ model: HMExploreFilterViewModelTableViewRowModel) {
        self.optionButton.configuration?.title = "\(model.title)  \(model.count)"
        self.optionButton.configuration?.image = model.isSelected ? UIImage(systemName: "checkmark") : nil
        self.optionButton.configuration?.baseBackgroundColor = model.isSelected ? .sageGreen : .white
        self.optionButton.alpha = model.isEnabled ? 1 : 0.4
        self.isAccessibilityElement = true
        self.accessibilityLabel = "\(model.title)，\(model.count) 間"
        self.accessibilityTraits = model.isSelected ? [.button, .selected] : .button
        if !model.isEnabled && !model.isSelected { self.accessibilityTraits.insert(.notEnabled) }
    }
}
