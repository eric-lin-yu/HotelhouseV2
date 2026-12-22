//
//  HMExploreTableViewCell.swift
//  寶島旅社
//
//  Created by Eric Lin on 2022/11/15.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit
import CoreLocation

protocol HMExploreTableViewCellDelegate: AnyObject {
    /// 點擊電話按鈕
    func cellDidTapPhone(_ hotel: Hotel)
    /// 點擊收藏按鈕
    func cellDidTapFavorite(_ hotel: Hotel)
    /// 點擊定位按鈕
    func onLocationAction(_ hotel: Hotel)
    /// 點擊詳細說明
    func onDetailsAction(_ hotel: Hotel)
}

final class HMExploreTableViewCell: UITableViewCell {
    @IBOutlet private weak var cardView: UIView!
    @IBOutlet private weak var hotelimageView: UIImageView!
    @IBOutlet private weak var placeholderImageView: UIImageView!
    @IBOutlet private weak var nameLabel: UILabel!
    @IBOutlet private weak var descriptionLabel: UILabel!
    @IBOutlet private weak var priceLabel: UILabel!
    @IBOutlet private weak var hotleCalssLabel: UILabel!
    @IBOutlet private weak var addLabel: UILabel!
    @IBOutlet private weak var phoneBtn: UIButton!
    @IBOutlet private weak var locationButton: UIButton!
    @IBOutlet private weak var detailsButton: UIButton!
    @IBOutlet private weak var collectionsBtn: UIButton!
    @IBOutlet private weak var phoneView: UIView!
    @IBOutlet private weak var locationView: UIView!
    @IBOutlet private weak var descriptionView: UIView!
    
    weak var delegate: HMExploreTableViewCellDelegate?
    private var hotel: Hotel?
    private var imageTask: Task<Void, Never>?
    private var imageRequestID = UUID()
    
    private var interfaceStyleTraitRegistration: UITraitChangeRegistration?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        self.setupTraitObservers()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.setupTraitObservers()
    }

    override func awakeFromNib() {
        super.awakeFromNib()
        self.selectionStyle = .none
        self.backgroundColor = .clear
        self.contentView.backgroundColor = .clear
        self.placeholderImageView.image = UIImage(systemName: "photo")
        self.placeholderImageView.tintColor = .sageGreen
        self.phoneBtn.configuration?.image = UIImage(systemName: "phone")
        self.locationButton.configuration?.image = UIImage(systemName: "mappin.and.ellipse")
        for button in [self.phoneBtn, self.locationButton, self.collectionsBtn].compactMap({ $0 }) {
            button.configuration?.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
        }
        self.phoneBtn.accessibilityLabel = "撥打旅宿電話"
        self.locationButton.accessibilityLabel = "查看旅宿位置"
        self.detailsButton.accessibilityLabel = "詳細資料"
        self.updateBorderColors()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        self.imageTask?.cancel()
        self.imageTask = nil
        self.imageRequestID = UUID()
        self.hotel = nil
        self.delegate = nil
        self.hotelimageView.image = nil
        self.placeholderImageView.isHidden = false
    }

    deinit { self.imageTask?.cancel() }

    /// 呈現上層提供的資料與收藏狀態，不在 Cell 查詢資料庫。
    func configure(with hotel: Hotel, isFavorite: Bool) {
        self.hotel = hotel
        self.nameLabel.text = hotel.name
        self.descriptionLabel.text = hotel.description.trimmingCharacters(in: .whitespacesAndNewlines)
        self.descriptionLabel.isHidden = self.descriptionLabel.text?.isEmpty ?? true
        self.priceLabel.text = hotel.priceDisplayText
        self.hotleCalssLabel.text = hotel.hotelClass.description
        let region = hotel.addressInfo.city + hotel.addressInfo.town
        self.addLabel.text = region.isEmpty ? hotel.fullAddress : region
        self.addLabel.isHidden = self.addLabel.text?.isEmpty ?? true
        self.phoneBtn.isEnabled = !hotel.tel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        self.locationButton.isEnabled = CLLocationCoordinate2DIsValid(.init(latitude: hotel.py, longitude: hotel.px))
            && (hotel.py != 0 || hotel.px != 0)
        self.collectionsBtn.configuration?.image = UIImage(systemName: isFavorite ? "heart.fill" : "heart")
        self.collectionsBtn.configuration?.baseForegroundColor = isFavorite ? .orangeRed : .label
        self.collectionsBtn.accessibilityLabel = isFavorite ? "取消收藏 \(hotel.name)" : "收藏 \(hotel.name)"
        self.collectionsBtn.accessibilityTraits = isFavorite ? [.button, .selected] : .button
        self.loadCover(hotel.images.first?.url)
    }

    /// 沿用共用圖片快取，以獨立 loader 避免舊請求直接覆寫重用中的 imageView。
    private func loadCover(_ url: String?) {
        self.imageTask?.cancel()
        let requestID = UUID()
        self.imageRequestID = requestID
        self.hotelimageView.image = nil
        self.placeholderImageView.isHidden = false
        guard let url, !url.isEmpty else { return }
        self.imageTask = Task { [weak self] in
            let loader = UIImageView()
            let image = await loader.loadImage(from: url, placeholder: nil)
            guard !Task.isCancelled, let self, self.imageRequestID == requestID else { return }
            self.hotelimageView.image = image
            self.placeholderImageView.isHidden = image != nil
        }
    }

    /// CGColor 邊線跟隨專案系統色；尺寸與圓角維持由 XIB 設定。
    private func updateBorderColors() {
        for view in [self.cardView, self.phoneView, self.locationView, self.descriptionView].compactMap({ $0 }) {
            view.layer.borderColor = UIColor.separator.resolvedColor(with: self.traitCollection).cgColor
        }
    }
    
    private func setupTraitObservers() {
        guard self.interfaceStyleTraitRegistration == nil else { return }

        // 僅在深淺色模式變更時更新邊框色彩
        self.interfaceStyleTraitRegistration = self.registerForTraitChanges(
            [UITraitUserInterfaceStyle.self]
        ) { (cell: Self, previousTraitCollection: UITraitCollection) in
            guard previousTraitCollection.userInterfaceStyle != cell.traitCollection.userInterfaceStyle else {
                return
            }
            cell.updateBorderColors()
        }
    }
}

// MARK: - 操作回報
extension HMExploreTableViewCell {
    /// 回報電話操作。
    @IBAction private func phoneTapped() {
        guard let hotel = self.hotel else { return }
        self.delegate?.cellDidTapPhone(hotel)
    }

    /// 回報查看位置操作。
    @IBAction private func locationTapped() {
        guard let hotel = self.hotel else { return }
        self.delegate?.onLocationAction(hotel)
    }

    /// 完整覆蓋詳細資料區的按鈕回報導頁。
    @IBAction private func detailsTapped() {
        guard let hotel = self.hotel else { return }
        self.delegate?.onDetailsAction(hotel)
    }

    /// 收藏狀態由上層完成寫入後重新傳入，避免預先切換造成顯示不一致。
    @IBAction private func favoriteTapped() {
        guard let hotel = self.hotel else { return }
        self.delegate?.cellDidTapFavorite(hotel)
    }
}
