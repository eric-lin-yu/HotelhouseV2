//
//  HMSettingsViewController.swift
//  寶島旅社
//
//  Created by Eric Lin on 2022/10/14.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit

class HMSettingsViewController: HMBaseViewController {

    @IBOutlet weak var kanaheiImageView: UIImageView!
    @IBOutlet weak var tableView: UITableView!
    
    private let settingsFlowController = HMSettingsFlowController()
    private var foregroundTask: Task<Void, Never>?
    private var viewModel: HMSettingsViewModel
    
    init(viewModel: HMSettingsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: HMSettingsViewController.className, bundle: nil)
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
        
        navigationController?.setNavigationBarHidden(true, animated: animated)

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
        
        navigationController?.setNavigationBarHidden(false, animated: animated)

        self.foregroundTask?.cancel()
        self.foregroundTask = nil
    }
}

//MARK: - Private
extension HMSettingsViewController {
    private func setupUI() {
        self.setBackgroundTheme(.saWhite)
        self.kanaheiImageView.loadGif(name: GifImageNames.shared.aboutImageName)
    }
}

//MARK: - HMSettingsViewModelDelegate
extension HMSettingsViewController: HMSettingsViewModelDelegate {
    func reloadData() {
        self.tableView.reloadData()
    }
}

//MARK: - TableView
extension HMSettingsViewController: UITableViewDataSource, UITableViewDelegate {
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
        return self.viewModel.numberOfRowsInSection(section)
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
              let cellType = HMSettingsViewModelCellType(rawValue: rowModel.cellType) else { return }
        
        switch cellType {
        case .hotelCount:
            HMCommonAlertManager.showAlert(title: "旅宿資料資訊",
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
        default:
            break
        }
    }
}
