//
//  AboutViewController.swift
//  寶島旅社
//
//  Created by Eric Lin on 2022/10/14.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit

class AboutViewController: UIViewController {

    @IBOutlet weak var kanaheiImageView: UIImageView!
    @IBOutlet weak var tableView: UITableView!
    
    private let settingsFlowController = HMSettingsFlowController()
    private var foregroundTask: Task<Void, Never>?
    private var viewModel: AboutViewModel
    
    init(viewModel: AboutViewModel) {
        self.viewModel = viewModel
        super.init(nibName: AboutViewController.className, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.setupUI()
        self.viewModel.delegate = self
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.viewModel.refresh()
        self.foregroundTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification) {
                guard !Task.isCancelled else { return }
                self?.viewModel.refresh()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.foregroundTask?.cancel()
        self.foregroundTask = nil
    }
}

//MARK: - Private

extension AboutViewController {
    
    private func setupUI() {
        self.navigationItem.title = self.viewModel.page.title
        self.kanaheiImageView.loadGif(name: GifImageNames.shared.aboutImageName)
    }
}


//MARK: - AboutViewModelDelegate

extension AboutViewController: AboutViewModelDelegate {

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
extension AboutViewController: UITableViewDataSource, UITableViewDelegate {
    // section
    func numberOfSections(in tableView: UITableView) -> Int {
        return self.viewModel.numberOfSections()
    }
    
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let sectionType = self.viewModel.contents[section].section
        let header = Bundle.main.loadNibNamed("HMSectionTitleView", owner: nil)?.first as? HMSectionTitleView
        header?.configure(title: sectionType.title)
        return header
    }
    
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return UITableView.automaticDimension
    }
    
    // row
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return self.viewModel.numberOfRows(in: section)
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let rowModel = self.viewModel.rowModel(at: indexPath)
        
        let cell = tableView.cellAutoIdentifier(HMSettingTableViewCell.self, indexPath: indexPath) as! HMSettingTableViewCell
        cell.configure(with: rowModel.cellModel)
        cell.selectionStyle = rowModel.isClickable ? .default : .none
        return cell

    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        // 取得該 Row 的資料模型
        let rowModel = self.viewModel.rowModel(at: indexPath)
        
        guard rowModel.isClickable else { return }
        switch rowModel.type {
        case .hotelCount:
            HMCommonAlertViewController.showAlert(title: "旅宿資料資訊",
                                                  message: self.viewModel.hotelDataDescription,
                                                  primaryButtonTitle: "知道了")
        case .apiSource:
            self.settingsFlowController.start(.source, from: self)
        case .locationPermission:
            self.settingsFlowController.start(.deviceSettings, from: self)
        case .downloadSettings:
            self.settingsFlowController.start(.download, from: self)
        case .mapSettings:
            self.settingsFlowController.start(.map, from: self)
        case .searchRadius:
            let actions = HMMapRadius.allCases.map { radius in
                HMCommonAlertAction(title: (self.viewModel.mapPreferences.radius == radius ? "✓ " : "") + radius.title) { [weak self] in
                    self?.viewModel.setMapRadius(radius)
                }
            }
            HMCommonAlertViewController.showAlert(title: "搜尋範圍",
                                                  message: "只顯示地圖中心指定半徑內的旅店，已選目的地會保留。",
                                                  actions: actions + [HMCommonAlertAction(title: "取消", style: .cancel)],
                                                  preferredStyle: .actionSheet,
                                                  sourceView: tableView.cellForRow(at: indexPath))
        case .pinStyle:
            let actions = HMMapPinStyle.allCases.map { style in
                HMCommonAlertAction(title: (self.viewModel.mapPreferences.pinStyle == style ? "✓ " : "") + style.title) { [weak self] in
                    self?.viewModel.setMapPinStyle(style)
                }
            }
            HMCommonAlertViewController.showAlert(title: "一般旅店標記",
                                                  message: "收藏旅店保留愛心。",
                                                  actions: actions + [HMCommonAlertAction(title: "取消", style: .cancel)],
                                                  preferredStyle: .actionSheet,
                                                  sourceView: tableView.cellForRow(at: indexPath))
        case .resetMap:
            HMCommonAlertViewController.showAlert(title: "還原地圖預設值",
                                                  message: "搜尋範圍改為 1 公里，旅店標記改為床鋪。",
                                                  primaryButtonTitle: "還原",
                                                  secondaryButtonTitle: "取消",
                                                  primaryButtonAction: { [weak self] in self?.viewModel.resetMapPreferences() })
        case .removeOfflineData:
            HMCommonAlertViewController.showAlert(title: "移除離線資料",
                                                  message: "將切回每日網路資料，無法連線時使用備援。收藏、筆記與每日網路快取都會保留。",
                                                  primaryButtonTitle: "移除", primaryButtonStyle: .destructive,
                                                  secondaryButtonTitle: "取消", primaryButtonAction: { [weak self] in
                    self?.viewModel.removeOfflineData()
                })
        case .downloadData:
            let message = "即將連線下載全台旅宿資料，完成後優先使用離線資料。\n預計大小：約 4.5 MB\n建議使用 Wi-Fi 環境下載。"
          
            self.showAlertClosure(title: "下載離線資料",
                                  message: message,
                                  okBtn: "開始下載",
                                  handler: {
                self.viewModel.fetchLatestData()
            })
        default:
            // 其他項目目前不需處理點擊
            break
        }
    }
}
