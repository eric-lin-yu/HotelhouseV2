//
//  CollectionsMapViewModel.swift
//  寶島旅社
//
//  Created by Eric Lin on 2025/12/31.
//  Copyright © 2025 Eric Lin. All rights reserved.
//

import Foundation
import MapKit

// MARK: - HMCollectionsMapViewModelDelegate
protocol HMCollectionsMapViewModelDelegate: AnyObject {
    /// 通知收藏旅宿清單或地圖標記資料已更新，需重新整理地圖與底部卡片列表
    func didUpdateCollections()

    /// 通知各收藏旅宿與目前位置的距離資訊已更新
    func didUpdateDistances()

    /// 通知收藏地圖資料載入或相關操作失敗
    func didFailWithError()
}

/// 地圖與列表共用同一份收藏、搜尋與篩選狀態。
@MainActor
final class CollectionsMapViewModel: CollectionsViewModelDelegate {
    let collections: CollectionsViewModel
    weak var delegate: HMCollectionsMapViewModelDelegate?
    private weak var previousDelegate: CollectionsViewModelDelegate?
    private(set) var annotations: [HMCollectionMapAnnotation] = []
    private(set) var selectedID: String?
    private var location: CLLocation?
    private(set) var models: [HMHotelMapCellModel] = []

    init(collections: CollectionsViewModel) {
        self.collections = collections
    }

    /// 接管目前可見頁的資料通知，重新讀取筆記異動。
    func activate() {
        if self.collections.delegate !== self { self.previousDelegate = self.collections.delegate }
        self.collections.delegate = self
        self.collections.loadHotels()
    }

    /// 關閉地圖後將通知交回列表。
    func deactivate() {
        if self.collections.delegate === self { self.collections.delegate = self.previousDelegate }
    }

    /// 更新定位；未授權時傳 nil，距離不沿用舊位置。
    func setLocation(_ location: CLLocation?) {
        self.location = location
        self.buildViewModel()
        self.delegate?.didUpdateDistances()
    }

    /// 依 ID 選取，回傳是否真的切換項目。
    @discardableResult
    func setSelectedID(_ id: String) -> Bool {
        guard self.models.contains(where: { $0.hotel?.id == id }), self.selectedID != id else { return false }
        self.selectedID = id
        return true
    }

    /// 選取位置與目前篩選結果一致。
    func selectedIndex() -> Int? { self.models.firstIndex { $0.hotel?.id == self.selectedID } }

    /// 安全取得卡片資料。
    func model(at index: Int) -> HMHotelMapCellModel? {
        self.models.indices.contains(index) ? self.models[index] : nil
    }

    /// 建立圖針專用呈現模型，不讓 View 依賴卡片模型。
    func annotationModel(for hotelID: String) -> HMHotelMapAnnotationModel? {
        guard let model = self.models.first(where: { $0.hotel?.id == hotelID }) else { return nil }
        return HMHotelMapAnnotationModel(title: model.titleText, summary: model.pinSummary,
            status: model.hasNote ? .noted : .favorite, isSelected: hotelID == self.selectedID)
    }

    /// 重建卡片顯示資料並保留仍存在的標記物件。
    private func buildViewModel() {
        self.models = self.collections.visibleItems.enumerated().compactMap { index, item in
            guard let card = self.collections.rowModelAtIndexPath(IndexPath(row: index, section: 0))?.cellModel as? CollectionsTableViewCellModel else { return nil }
            let model = HMHotelMapCellModel()
            model.hotel = item.hotel
            model.titleText = card.titleText
            model.subTitleText = [item.region, item.hotel.town ?? ""].filter { !$0.isEmpty }.joined(separator: "・")
            model.ratingText = card.ratingText
            model.previewText = card.previewText.isEmpty ? (item.hasNote ? "已記錄住宿資訊" : "記下這次住宿的心得") : card.previewText
            model.photoCountText = "\(item.note?.photoFileNames.count ?? 0) 張照片"
            model.isFavorited = true
            model.actions = [.init(action: .note), .init(action: .details)]
            model.hasNote = item.hasNote
            model.pinSummary = "我的 \(item.rating.map { String(format: "%.1f", Double($0)) } ?? "未評分")・\(item.hasNote ? "有筆記" : "無筆記")"
            model.localCoverURL = card.localCoverURL
            model.remoteCoverURL = card.remoteCoverURL
            if let location = self.location {
                let distance = location.distance(from: CLLocation(latitude: item.hotel.py, longitude: item.hotel.px))
                model.distanceText = String(format: "距離 %.1f 公里", distance / 1000)
            }
            return model
        }
        let existing = Dictionary(uniqueKeysWithValues: self.annotations.map { ($0.hotelID, $0) })
        self.annotations = self.models.compactMap { model in
            guard let hotel = model.hotel, CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)) else { return nil }
            let annotation = existing[hotel.id] ?? HMCollectionMapAnnotation(hotel: hotel)
            annotation.title = model.titleText
            annotation.subtitle = model.pinSummary
            return annotation
        }
        if !self.models.contains(where: { $0.hotel?.id == self.selectedID }) { self.selectedID = self.models.first?.hotel?.id }
    }

    /// 收藏或筆記異動後同步地圖與卡片。
    func reloadData() {
        self.buildViewModel()
        self.delegate?.didUpdateCollections()
    }

    /// 轉交資料讀取失敗。
    func viewModelDidFail() { self.delegate?.didFailWithError() }
}

final class HMCollectionMapAnnotation: MKPointAnnotation {
    let hotelID: String
    init(hotel: Hotel) {
        self.hotelID = hotel.id
        super.init()
        self.coordinate = CLLocationCoordinate2D(latitude: hotel.py, longitude: hotel.px)
    }
}
