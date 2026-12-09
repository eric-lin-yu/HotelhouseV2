import UIKit

final class HMMapSettingsViewController: HMBaseViewController {
    @IBOutlet private weak var tableView: UITableView!
    private let viewModel: HMMapSettingsViewModel

    init(viewModel: HMMapSettingsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: "HMMapSettingsViewController", bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "地圖"
        self.setBackgroundTheme(.saWhite)
        self.viewModel.delegate = self
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.viewModel.refresh()
    }
}

// MARK: - ViewModel Delegate
extension HMMapSettingsViewController: HMMapSettingsViewModelDelegate {
    /// 地圖偏好變更後刷新顯示值。
    func mapSettingsDidUpdate() {
        self.tableView.reloadData()
    }
}
//MARK: - TableView
extension HMMapSettingsViewController: UITableViewDataSource, UITableViewDelegate {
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
              let cellType = HMMapSettingsViewModelCellType(rawValue: rowModel.cellType) else { return }
        
        switch cellType {
        case .searchRadius:
            let actions = HMMapRadius.allCases.map { radius in
                HMCommonAlertManager.Option(title: (self.viewModel.mapPreferences.radius == radius ? "✓ " : "") + radius.title) { [weak self] in
                    self?.viewModel.setMapRadius(radius)
                }
            }
            HMCommonAlertManager.showAlert(title: "搜尋範圍",
                                           message: "只顯示地圖中心指定半徑內的旅店，已選目的地會保留。",
                                           actions: actions + [HMCommonAlertManager.Option(title: "取消", style: .cancel)],
                                           preferredStyle: .actionSheet,
                                           sourceView: tableView.cellForRow(at: indexPath))
        case .pinStyle:
            let actions = HMMapPinStyle.allCases.map { style in
                HMCommonAlertManager.Option(title: (self.viewModel.mapPreferences.pinStyle == style ? "✓ " : "") + style.title) { [weak self] in
                    self?.viewModel.setMapPinStyle(style)
                }
            }
            HMCommonAlertManager.showAlert(title: "一般旅店標記",
                                           message: "收藏旅店保留愛心。",
                                           actions: actions + [HMCommonAlertManager.Option(title: "取消", style: .cancel)],
                                           preferredStyle: .actionSheet,
                                           sourceView: tableView.cellForRow(at: indexPath))
        case .resetMap:
            HMCommonAlertManager.showAlert(title: "還原地圖預設值",
                                           message: "搜尋範圍改為 1 公里，旅店標記改為床鋪。",
                                           primaryButtonTitle: "還原",
                                           primaryButtonStyle: .destructive,
                                           secondaryButtonTitle: "取消",
                                           primaryButtonAction: { [weak self] in
                self?.viewModel.resetMapPreferences()
            })
        }
    }
}
