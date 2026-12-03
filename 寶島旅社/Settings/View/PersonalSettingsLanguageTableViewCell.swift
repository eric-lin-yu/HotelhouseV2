//
//  PersonalSettingsLanguageTableViewCell.swift
//  CathayWalletPodTest
//
//  Created by Eric Lin on 2023/3/16.
//

import UIKit

class PersonalSettingsLanguageTableViewCell: UITableViewCell {
    //MARK: - UIs
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        
        selectionStyle = .none
        backgroundColor = .secondarySystemGroupedBackground
        
        // addsubView
        contentView.addSubview(titleLabel)
        contentView.addSubview(subtitleLabel)
        
        setupConstraint()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    //MARK: - setup Constraint
    /// 以直向多行內容決定 Cell 高度，完整呈現權限用途及資料日期；水平方向統一使用 leading／trailing。
    private func setupConstraint() {
        let topContentViewAnchor = self.contentView.topAnchor
        let leadingContentViewAnchor = self.contentView.leadingAnchor
        let trailingContentViewAnchor = self.contentView.trailingAnchor
        let bottomContentViewAnchor = self.contentView.bottomAnchor
        
        NSLayoutConstraint.activate([
            self.titleLabel.topAnchor.constraint(equalTo: topContentViewAnchor, constant: 14),
            self.titleLabel.leadingAnchor.constraint(equalTo: leadingContentViewAnchor, constant: 20),
            self.titleLabel.trailingAnchor.constraint(equalTo: trailingContentViewAnchor, constant: -20),
            self.subtitleLabel.topAnchor.constraint(equalTo: self.titleLabel.bottomAnchor, constant: 6),
            self.subtitleLabel.leadingAnchor.constraint(equalTo: leadingContentViewAnchor, constant: 20),
            self.subtitleLabel.trailingAnchor.constraint(equalTo: trailingContentViewAnchor, constant: -20),
            self.subtitleLabel.bottomAnchor.constraint(equalTo: bottomContentViewAnchor, constant: -14)
        ])
    }
    
    func configure(title: String,
                   subtitle: String,
                   tap: UITapGestureRecognizer? = nil) {
        
        titleLabel.text = title
        subtitleLabel.text = subtitle
        
        if let tap {
            subtitleLabel.addGestureRecognizer(tap)
            subtitleLabel.isUserInteractionEnabled = true
            subtitleLabel.textColor = .blue
        }
    }
    
}
