//
//  HotelDetailViewController.swift
//  寶島旅社
//
//  Created by Eric Lin on 2022/10/20.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit

class HotelDetailsViewController: HMBaseViewController {
    weak var flowDelegate: (any HMFlowControllerDelegate)?
    private let returnsToExplorationMap: Bool

    
    @IBOutlet weak var tableView: UITableView!
    
    private var viewModel: HotelDetailsViewModel
    
    init(viewModel: HotelDetailsViewModel, returnsToExplorationMap: Bool = false) {
        self.returnsToExplorationMap = returnsToExplorationMap
        self.viewModel = viewModel
        super.init(nibName: HotelDetailsViewController.className, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        navigationItem.title = viewModel.hotelName
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "phone.circle"), style: .plain, target: self, action: #selector(callPhoneBtn))
        
        self.setBackgroundTheme(.saWhite)
    }
    
    /// 撥打電話。
    @objc func callPhoneBtn() {
        self.callPhoneOnBase(name: self.viewModel.hotelModel.name, phoneNumber: self.viewModel.hotelModel.tel)
    }
    
    /// 將查看旅店網站事件交由 Flow 處理。
    @objc func getOpenWebView() {
        self.flowDelegate?.nextWithRequestData(
            requestData: [HMHotelEntrance.description: HMHotelEntrance.website(self.viewModel.hotelModel)],
            vcClass: HotelDetailsViewController.self
        )
    }
}

//MARK: - Private
extension HotelDetailsViewController {
    
    /// 將查看位置事件交由 Flow 決定新增或返回地圖。
    private func navigateToMapDetail() {
        self.flowDelegate?.nextWithRequestData(
            requestData: [HMHotelEntrance.description: HMHotelEntrance.location(self.viewModel.hotelModel)],
            vcClass: HotelDetailsViewController.self
        )
    }
}

//MARK: - TableView

extension HotelDetailsViewController: UITableViewDataSource, UITableViewDelegate {
    
    func numberOfSections(in tableView: UITableView) -> Int {
        return viewModel.numberOfSections()
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.rowModel(at: section)?.cellModel.count ?? 0
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let rowModel = viewModel.rowModel(at: indexPath.section) else {
            return UITableViewCell()
        }
        
        switch rowModel.sectionType {
        case .hotelImage:
            let cell = tableView.cellAutoIdentifier(HotelDetailCollectionTableViewCell.self, indexPath: indexPath) as! HotelDetailCollectionTableViewCell
            
            if let images = rowModel.cellModel.first as? [HotelImage] {
                cell.configure(with: images)
            }
            return cell
            
        case .hotelDetails:
            let cell = tableView.cellAutoIdentifier(HotelDetailsTableViewCell.self, indexPath: indexPath) as! HotelDetailsTableViewCell
            cell.configure(hotel: viewModel.hotelModel, delegate: self)
            return cell
            
        case .hotelDescription:
            let cell = tableView.cellAutoIdentifier(HotelDescriptionTableViewCell.self, indexPath: indexPath) as! HotelDescriptionTableViewCell
            cell.configure(dataModel: viewModel.hotelModel)
            return cell
            
        case .hotelExtra:
            let cell = tableView.cellAutoIdentifier(HotelExtraDetailsTableViewCell.self, indexPath: indexPath) as! HotelExtraDetailsTableViewCell
            cell.configure(dataModel: viewModel.hotelModel)
            return cell
            
        case .hotelMap:
            let cell = tableView.cellAutoIdentifier(HotelMapTableViewCell.self, indexPath: indexPath) as! HotelMapTableViewCell
            cell.configure(dataModel: viewModel.hotelModel)
            return cell
        }
    }
    
    /// 顯示旅宿資料代碼及地圖入口說明，收藏卡片不再佔用空間呈現代碼。
    /// - Parameters:
    ///   - tableView: 明細列表。
    ///   - section: 目前區段。
    /// - Returns: 地圖操作說明，其他區段不顯示。
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard let sectionType = self.viewModel.rowModel(at: section)?.sectionType else { return nil }
        switch sectionType {
        case .hotelDetails:
            return "旅宿資料代碼：\(self.viewModel.hotelModel.id)"
        case .hotelMap:
            return self.returnsToExplorationMap ? "返回地圖查看" : "查看旅店位置"
        default:
            return nil
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let rowModel = viewModel.rowModel(at: indexPath.section) else { return }
        
        // 當使用者點擊地圖 Cell 時
        if rowModel.sectionType == .hotelMap {
            navigateToMapDetail()
        }
    }
}

//MARK: - HotelDetailsTableViewCellDelegate
extension HotelDetailsViewController: HotelDetailsTableViewCellDelegate {
    
    /// 點擊收藏按鈕
    func didTapFavoriteToggle() {
        HMCollectionsFlowController.requestFavoriteChange(self.viewModel.hotelModel, realmManager: RealmManager.shard) { [weak self] in
            self?.tableView.reloadData()
        }
    }
    
    /// 點擊 web
    func webLabelTapped() {
        self.getOpenWebView()
    }
}
