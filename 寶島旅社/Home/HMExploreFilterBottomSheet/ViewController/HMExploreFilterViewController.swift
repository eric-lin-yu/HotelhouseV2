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
    @IBOutlet private weak var noticeLabel: UILabel!
    weak var delegate: HMExploreFilterViewControllerDelegate?
    private let viewModel: HMExploreFilterViewModel
    private let initialDimension: HMExploreFilterDimension?
    private var didScrollToInitialDimension = false

    init(viewModel: HMExploreFilterViewModel, initialDimension: HMExploreFilterDimension? = nil) {
        self.viewModel = viewModel
        self.initialDimension = initialDimension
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

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard !self.didScrollToInitialDimension, let dimension = self.initialDimension,
              let section = self.viewModel.sectionIndex(for: dimension) else { return }
        self.didScrollToInitialDimension = true
        self.tableView.scrollToRow(at: IndexPath(row: 0, section: section), at: .top, animated: false)
    }

    /// 清除只影響草稿，不關閉 sheet。
    @IBAction private func clearTapped() {
        self.viewModel.setCleared()
    }

    /// 明確套用包含零筆結果的草稿。
    @IBAction private func applyTapped() {
        self.delegate?.onApplyFiltersAction(self, filters: self.viewModel.filters)
    }
}

// MARK: - UITableViewDataSource / UITableViewDelegate
extension HMExploreFilterViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { self.viewModel.contents.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        self.viewModel.numberOfRows(in: section)
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        self.viewModel.contents[section].dimension.title
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.cellAutoIdentifier(HMExploreFilterOptionCell.self, indexPath: indexPath)
                as? HMExploreFilterOptionCell else {
            return UITableViewCell()
        }
        cell.configure(self.viewModel.rowModel(at: indexPath))
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        self.viewModel.setOption(at: indexPath)
    }
}

// MARK: - HMExploreFilterViewModelDelegate
extension HMExploreFilterViewController: HMExploreFilterViewModelDelegate {
    
    /// 即時計算草稿結果與缺價提示，不更動背景結果列表。
    func filterDraftDidUpdate() {
        self.applyButton.configuration?.title = "顯示 \(self.viewModel.resultCount) 間"
        self.noticeLabel.text = self.viewModel.missingPriceCount > 0
            ? "已隱藏 \(self.viewModel.missingPriceCount) 間未提供價格"
            : "搜尋決定範圍，篩選只在範圍內縮小"
        self.tableView.reloadData()
    }
}
