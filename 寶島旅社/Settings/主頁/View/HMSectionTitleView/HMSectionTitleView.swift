//
//  HMSectionTitleView.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/10/8.
//

import UIKit

final class HMSectionTitleView: UIView {
    
    @IBOutlet private weak var titleLabel: UILabel!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        self.titleLabel.font = .preferredFont(forTextStyle: .headline)
        self.titleLabel.adjustsFontForContentSizeCategory = true
        self.titleLabel.textColor = .secondaryLabel
        self.titleLabel.accessibilityTraits.insert(.header)
    }

    /// 配置區塊標題。
    /// - Parameter title: 區塊標題文字。
    func configure(title: String) {
        self.titleLabel.text = title
    }
}
