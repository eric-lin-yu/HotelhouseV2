//
//  HMExploreFilterViewController.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/18.
//  Copyright © 2026 Eric Lin. All rights reserved.
//


import UIKit

// MARK: - HMExploreFilterViewControllerDelegate
protocol HMExploreFilterViewControllerDelegate: AnyObject {
    func onApplyFiltersAction(_ controller: HMExploreFilterViewController, filters: HMExploreFilterState)
}

final class HMExploreFilterViewController: UIViewController {
    @IBOutlet private weak var tableView: UITableView!
    @IBOutlet private weak var applyButton: UIButton!
    weak var delegate: HMExploreFilterViewControllerDelegate?
    private let viewModel: HMExploreFilterViewModel

    init(viewModel: HMExploreFilterViewModel) {
        self.viewModel = viewModel
        super.init(nibName: HMExploreFilterViewController.className, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.viewModel.delegate = self
        self.filterDraftDidUpdate()
    }


    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != self.traitCollection.preferredContentSizeCategory,
           self.isViewLoaded {
            self.filterDraftDidUpdate()
        }
    }

    /// 清除只影響草稿，不關閉 sheet。
    @IBAction private func clearTapped() {
        self.viewModel.setCleared()
    }

    /// 僅提交有結果的草稿。
    @IBAction private func applyTapped() {
        guard self.viewModel.resultCount > 0 else { return }
        self.delegate?.onApplyFiltersAction(self, filters: self.viewModel.filters)
    }
}

// MARK: - UITableViewDataSource / UITableViewDelegate
extension HMExploreFilterViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { self.viewModel.contents.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 1
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        self.viewModel.contents[section].dimension.title
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.cellAutoIdentifier(HMExploreFilterOptionCell.self, indexPath: indexPath)
                as? HMExploreFilterOptionCell else {
            return UITableViewCell()
        }
        cell.delegate = self
        cell.configure(self.viewModel.contents[indexPath.section],
                       footer: self.viewModel.contents[indexPath.section].dimension == .price && self.viewModel.missingPriceCount > 0
                        ? "已隱藏 \(self.viewModel.missingPriceCount) 間未提供價格" : nil)
        return cell
    }


}

// MARK: - HMExploreFilterViewModelDelegate
extension HMExploreFilterViewController: HMExploreFilterViewModelDelegate {
    
    /// 即時計算草稿結果與缺價提示，不更動背景結果列表。
    func filterDraftDidUpdate() {
        self.applyButton.isEnabled = self.viewModel.resultCount > 0
        self.applyButton.configuration?.title = self.viewModel.resultCount > 0
            ? "顯示 \(self.viewModel.resultCount) 間" : "沒有符合的旅宿"
        self.applyButton.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont.preferredFont(forTextStyle: .headline)
            return attributes
        }
        self.tableView.reloadData()
    }
}


// MARK: - HMExploreFilterOptionCellDelegate
extension HMExploreFilterViewController: HMExploreFilterOptionCellDelegate {
    /// 晶片與開關只更新對應維度的草稿。
    func onOptionAction(dimension: HMExploreFilterDimension, index: Int) {
        guard let section = self.viewModel.sectionIndex(for: dimension) else { return }
        self.viewModel.setOption(at: IndexPath(row: index, section: section))
    }
}
