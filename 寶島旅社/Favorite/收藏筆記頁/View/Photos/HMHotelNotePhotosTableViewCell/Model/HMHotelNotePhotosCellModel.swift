//
//  HMHotelNotePhotosCellModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/8.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

class HMHotelNotePhotosCellModel: HMCommonCellModel {
    /// 照片
    var photos: [HMHotelNotePhoto] = []
    /// 是否讀取中
    var isLoading: Bool = false
}
