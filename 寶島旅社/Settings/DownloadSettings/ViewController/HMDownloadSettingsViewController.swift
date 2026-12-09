//
//  HMDownloadSettingsViewController.swift
//  寶島旅社
//
//  Created by Eric Lin on 2026/12/06.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit

final class HMDownloadSettingsViewController: HMBaseViewController {
    @IBOutlet private weak var tableView: UITableView!
    private let viewModel: HMDownloadSettingsViewModel

    init(viewModel: HMDownloadSettingsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: "HMDownloadSettingsViewController", bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "下載"
        self.setBackgroundTheme(.saWhite)
        self.viewModel.delegate = self
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.viewModel.refresh()
    }
}

// MARK: - ViewModel Delegate
extension HMDownloadSettingsViewController: HMDownloadSettingsViewModelDelegate {
    /// 顯示或結束離線資料操作的進度提示。
    func setDownloadProcessing(_ isProcessing: Bool) {
        if isProcessing {
            LoadingPageView.shard.show()
        } else {
            LoadingPageView.shard.dismiss()
        }
    }

    func reloadData() {
        self.tableView.reloadData()
    }

    func viewModelDidFail(_ error: Error) {
        DispatchQueue.main.async {
            LoadingPageView.shard.dismiss()
            self.view.showToast(text: "資料讀取失敗")
            #if DEBUG
            print(error)
            #endif
        }
    }
    
    /// 離線移除完成後顯示結果。
    func offlineRemovalDidSucceed() {
        self.view.showToast(text: "離線資料已移除，收藏與筆記已保留")
    }

    func onDownloadSuccess(isAlreadyLatest: Bool) {
        let message = isAlreadyLatest ? "目前的資料庫已是最新版本囉！" : "資料更新完成！目前共有 \(HotelDataManager.shared.totalCount) 筆旅宿。"
        self.view.showToast(text: message)
    }
}

//MARK: - TableView
extension HMDownloadSettingsViewController: UITableViewDataSource, UITableViewDelegate {
    // section
    func numberOfSections(in tableView: UITableView) -> Int {
        return self.viewModel.numberOfSections()
    }
    
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let sectionTitleView = Bundle.main.loadNibNamed(HMSectionTitleView.className, owner: nil)?.first as? HMSectionTitleView else {
            return nil
        }
        let title = self.viewModel.sectionTitle(at: section)
        sectionTitleView.configure(title: title)
        return sectionTitleView
    }
    
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return UITableView.automaticDimension
    }
    
    // row
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return self.viewModel.numberOfRows(in: section)
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let rowModel = viewModel.rowModelAtIndexPath(indexPath) else {
            return UITableViewCell()
        }
        
        let cell = tableView.cellAutoIdentifier(HMSettingTableViewCell.self, indexPath: indexPath) as! HMSettingTableViewCell
        
        if let cellModel = rowModel.cellModel as? HMSettingTableViewCellModel {
            cell.configure(with: cellModel)
        }
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        guard let rowModel = self.viewModel.rowModelAtIndexPath(indexPath),
              let cellType = HMDownloadSettingsViewModelCellType(rawValue: rowModel.cellType) else { return }
        
        switch cellType {
        case .cacheHotelCount:
            HMCommonAlertManager.showAlert(title: "旅宿資料資訊",
                                           message: self.viewModel.hotelDataDescription,
                                           primaryButtonTitle: "知道了")
        case .removeOfflineData:
            HMCommonAlertManager.showAlert(title: "移除離線資料",
                                           message: "將切回每日網路資料，無法連線時使用備援。\n收藏、筆記與每日網路快取都會保留。",
                                           primaryButtonTitle: "移除",
                                           primaryButtonStyle: .destructive,
                                           secondaryButtonTitle: "取消",
                                           primaryButtonAction: { [weak self] in
                self?.viewModel.removeOfflineData()
            })
        case .downloadData:
            let message = "即將連線下載全台旅宿資料，完成後優先使用離線資料。\n預計大小：約 4.5 MB\n建議使用 Wi-Fi 環境下載。"
            
            HMCommonAlertManager.showAlert(title: "下載離線資料",
                                           message: message,
                                           primaryButtonTitle: "開始下載",
                                           secondaryButtonTitle: "取消",
                                           primaryButtonAction: { [weak self] in
                self?.viewModel.fetchLatestData()
            })
        }
    }
}
