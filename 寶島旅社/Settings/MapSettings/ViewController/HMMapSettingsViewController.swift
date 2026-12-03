import UIKit

final class HMMapSettingsViewController: UIViewController {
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
        self.tableView.dataSource = self
        self.tableView.delegate = self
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
        default:
            break
        }
    }
}
