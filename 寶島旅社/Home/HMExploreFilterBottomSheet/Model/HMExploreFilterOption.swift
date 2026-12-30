//
//  HMExploreFilterOption.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

/// 探索旅宿篩選條件選項，用於表示使用者選取或套用的單一篩選維度
enum HMExploreFilterOption {
    /// 依旅宿類型或分類名稱篩選（例如飯店、民宿、露營區）
    case type(String)
    /// 依價格區間分桶篩選；為 `nil` 時表示清除或停用價格篩選
    case price(HMExplorePriceBucket?)
    /// 隱藏已收藏的旅宿項目
    case hideSaved
    /// 依指定設施條件篩選（例如停車場、泳池、寵物友善）
    case facility(HMExploreFacility)
    /// 依地區或縣市名稱篩選
    case region(String)
}
