//
//  HMSettingTableViewCell.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/9.
//

import UIKit

protocol HMSettingTableViewCellDelegate: AnyObject {
    /// Switch 狀態變更
    func settingCell(didChangeToggle isOn: Bool)
}

class HMSettingTableViewCell: UITableViewCell {

    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var subtitleLabel: UILabel!
    @IBOutlet private weak var rightLabel: UILabel!
    @IBOutlet private weak var arrowImageView: UIImageView!
    @IBOutlet private weak var copyrightImageView: UIImageView!
    @IBOutlet private weak var toggleSwitch: UISwitch!
    
    weak var delegate: HMSettingTableViewCellDelegate?
    
    override func awakeFromNib() {
        super.awakeFromNib()
        self.titleLabel.font = .preferredFont(forTextStyle: .body)
        self.subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        self.rightLabel.font = .preferredFont(forTextStyle: .body)
        for label in [self.titleLabel, self.subtitleLabel, self.rightLabel] {
            label?.adjustsFontForContentSizeCategory = true
        }
        self.subtitleLabel.textColor = .secondaryLabel
        self.rightLabel.textColor = .secondaryLabel
        self.arrowImageView.tintColor = .tertiaryLabel
        self.arrowImageView.isAccessibilityElement = false
        self.resetAccessoryViews()
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        self.delegate = nil
        self.contentView.alpha = 1.0
        self.isUserInteractionEnabled = true
        self.titleLabel.textColor = UIColor.gray3E3E3E
        self.resetAccessoryViews()
    }
    
    /// Setup CellModel
    /// - Parameter model: SettingTableViewCellModel
    /// - Parameter isEnabled: 是否鎖定
    func configure(with model: HMSettingTableViewCellModel, isEnabled: Bool = true) {
        self.titleLabel.text = model.titleText
        self.titleLabel.textColor = model.titleTextColor
        
        self.subtitleLabel.text = model.subTitleText
        let hasSubtitle = !model.subTitleText.isEmpty
        self.subtitleLabel.isHidden = !hasSubtitle
        
        self.rightLabel.text = model.rightText
        self.resetAccessoryViews()
        
        self.contentView.alpha = isEnabled ? 1.0 : 0.5
        self.isUserInteractionEnabled = isEnabled
        
        switch model.cellStyle {
        case .arrow:
            self.arrowImageView.isHidden = false
            self.rightLabel.isHidden = model.rightText == ""
            
        case .toggle(let isOn):
            self.toggleSwitch.isHidden = false
            self.toggleSwitch.isOn = isOn
            
        case .info:
            self.rightLabel.isHidden = model.rightText == ""
            
        case .copyright:
            self.copyrightImageView.isHidden = false
            self.arrowImageView.isHidden = false
            self.rightLabel.isHidden = true
            
        case .check(let isSelected):
            self.rightLabel.isHidden = true
            self.arrowImageView.image = UIImage(named: isSelected ? "ic_radio_selected" : "ic_radio_unselected")
            self.arrowImageView.isHidden = false
        }
    }
    
    /// 修改 Switch 狀態
    /// - Parameters:
    ///   - isOn: Bool
    func setToggle(isOn: Bool) {
        self.toggleSwitch.setOn(isOn, animated: true)
    }
    
    @IBAction private func handleToggleChanged(_ sender: UISwitch) {
        self.delegate?.settingCell(didChangeToggle: sender.isOn)
    }
}

// MARK: - Private
extension HMSettingTableViewCell {
    
    /// 重用前還原右側配件，避免箭頭、文字與開關狀態殘留。
    private func resetAccessoryViews() {
        self.arrowImageView.image = UIImage(systemName: "chevron.right")
        self.arrowImageView.isHidden = true
        self.toggleSwitch.isHidden = true
        self.rightLabel.isHidden = true
        self.copyrightImageView.isHidden = true
    }
}
