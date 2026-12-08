//
//  HMHotelNoteStayFieldCellModel.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/8.
//  Copyright © 2026 Eric Lin. All rights reserved.
//
import UIKit

struct HMHotelNoteStayFieldCellModel {
    let field: HMHotelNoteStayField
    let value: String
    let date: Date?
    let nights: Int?
    let error: String?
    let costMinorUnits: Int?
}
