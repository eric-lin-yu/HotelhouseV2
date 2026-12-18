//
//  HMExploreFilterViewModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import Foundation

enum HMExploreFilterViewModelCellType {
    case option
}

struct HMExploreFilterViewModelTableViewRowModel {
    let cellType: HMExploreFilterViewModelCellType = .option
    let option: HMExploreFilterOption
    let title: String
    let count: Int
    let isSelected: Bool
    var isEnabled: Bool { self.count > 0 }
}

struct HMExploreFilterSection {
    let dimension: HMExploreFilterDimension
    let rows: [HMExploreFilterViewModelTableViewRowModel]
}

// MARK: - HMExploreFilterViewModelDelegate
protocol HMExploreFilterViewModelDelegate: AnyObject {
    func filterDraftDidUpdate()
}

@MainActor
final class HMExploreFilterViewModel {
    weak var delegate: HMExploreFilterViewModelDelegate?
    private let hotels: [Hotel]
    private let savedIDs: Set<String>
    private let allowsRegions: Bool
    private(set) var filters: HMExploreFilterState
    private(set) var contents: [HMExploreFilterSection] = []
    private(set) var resultCount = 0
    private(set) var missingPriceCount = 0

    init(hotels: [Hotel], savedIDs: Set<String>, filters: HMExploreFilterState, allowsRegions: Bool) {
        self.hotels = hotels
        self.savedIDs = savedIDs
        self.filters = filters
        self.allowsRegions = allowsRegions
        self.buildViewModel()
    }

    /// 重建各維度筆數，排除該維度自身條件。
    func buildViewModel() {
        self.resultCount = self.filters.results(in: self.hotels, savedIDs: self.savedIDs).count
        self.missingPriceCount = self.filters.priceBucket == nil ? 0 :
            self.filters.excluding(.price).results(in: self.hotels, savedIDs: self.savedIDs)
                .filter { $0.referencePriceRange == nil }.count
        self.contents = HMExploreFilterDimension.allCases.compactMap { dimension in
            let candidates = self.filters.excluding(dimension).results(in: self.hotels, savedIDs: self.savedIDs)
            let options: [HMExploreFilterOption]
            switch dimension {
            case .types:
                let types = Set(self.hotels.map { $0.hotelClass.rawValue }).sorted()
                options = types.map { .type($0) }
            case .price:
                options = [.price(nil)] + HMExplorePriceBucket.allCases.map { .price($0) }
            case .saved: options = [.hideSaved]
            case .facilities: options = HMExploreFacility.allCases.map { .facility($0) }
            case .regions:
                guard self.allowsRegions else { return nil }
                options = Set(self.hotels.map { HMExploreSearchCriteria.normalized($0.addressInfo.city) }
                    .filter { !$0.isEmpty }).sorted().map { .region($0) }
            }
            let rows = options.map { self.createViewModel(option: $0, candidates: candidates) }
                .filter { dimension != .regions || $0.count > 0 }
            return rows.isEmpty ? nil : HMExploreFilterSection(dimension: dimension, rows: rows)
        }
    }

    /// 建立選項標題、facet 筆數及草稿選取狀態。
    private func createViewModel(option: HMExploreFilterOption, candidates: [Hotel]) -> HMExploreFilterViewModelTableViewRowModel {
        let title: String
        let selected: Bool
        let matching: [Hotel]
        switch option {
        case .type(let type):
            title = (HotelClass(rawValue: type) ?? .unknown).description
            selected = self.filters.types.contains(type)
            matching = candidates.filter { $0.hotelClass.rawValue == type }
        case .price(let bucket):
            title = bucket?.title ?? "不限價格"
            selected = self.filters.priceBucket == bucket
            matching = candidates.filter { hotel in
                bucket.map { bucket in hotel.referencePriceRange.map { $0.overlaps(bucket.range) } ?? false } ?? true
            }
        case .hideSaved:
            title = "隱藏已收藏"
            selected = self.filters.hideSaved
            matching = candidates.filter { !self.savedIDs.contains($0.id) }
        case .facility(let facility):
            title = facility.title
            selected = self.filters.facilities.contains(facility)
            matching = candidates.filter { facility.matches($0) }
        case .region(let region):
            title = region
            selected = self.filters.regions.contains(region)
            matching = candidates.filter { HMExploreSearchCriteria.normalized($0.addressInfo.city) == region }
        }
        return HMExploreFilterViewModelTableViewRowModel(option: option, title: title, count: matching.count, isSelected: selected)
    }

    func numberOfRows(in section: Int) -> Int { self.contents[section].rows.count }

    func rowModel(at indexPath: IndexPath) -> HMExploreFilterViewModelTableViewRowModel {
        self.contents[indexPath.section].rows[indexPath.row]
    }

    func sectionIndex(for dimension: HMExploreFilterDimension) -> Int? {
        self.contents.firstIndex { $0.dimension == dimension }
    }

    /// 更新草稿。零筆選項不能加入，已選項仍可取消以解除條件。
    func setOption(at indexPath: IndexPath) {
        let row = self.rowModel(at: indexPath)
        guard row.isEnabled || row.isSelected else { return }
        switch row.option {
        case .type(let value):
            if !self.filters.types.insert(value).inserted { self.filters.types.remove(value) }
        case .price(let value): self.filters.priceBucket = value
        case .hideSaved: self.filters.hideSaved.toggle()
        case .facility(let value):
            if !self.filters.facilities.insert(value).inserted { self.filters.facilities.remove(value) }
        case .region(let value):
            if !self.filters.regions.insert(value).inserted { self.filters.regions.remove(value) }
        }
        self.buildViewModel()
        self.delegate?.filterDraftDidUpdate()
    }

    /// 清除草稿中的全部篩選，保留上層搜尋與排序。
    func setCleared() {
        self.filters = HMExploreFilterState()
        self.buildViewModel()
        self.delegate?.filterDraftDidUpdate()
    }
}
