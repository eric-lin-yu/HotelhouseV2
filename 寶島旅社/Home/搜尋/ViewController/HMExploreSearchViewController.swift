//
//  HMExploreSearchViewController.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/14.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit

@MainActor
protocol HMExploreSearchViewControllerDelegate: AnyObject {
    func onSearchAction(_ controller: HMExploreSearchViewController, criteria: HMExploreSearchCriteria)
}

final class HMExploreSearchViewController: HMBaseViewController {
    @IBOutlet private weak var scrollView: UIScrollView!
    @IBOutlet private weak var keywordField: UITextField!
    @IBOutlet private weak var searchButton: UIButton!
    @IBOutlet private weak var locationButton: UIButton!
    @IBOutlet private weak var recentCapsules: HMSearchCapsuleGroupView!
    @IBOutlet private weak var popularCapsules: HMSearchCapsuleGroupView!
    @IBOutlet private weak var recentSection: UIStackView!
    @IBOutlet private weak var mascotView: UIImageView!

    weak var delegate: HMExploreSearchViewControllerDelegate?
    private let viewModel: HMExploreSearchViewModel

    init(viewModel: HMExploreSearchViewModel) {
        self.viewModel = viewModel
        super.init(nibName: HMExploreSearchViewController.className, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.viewModel.delegate = self
        self.overrideUserInterfaceStyle = .light
        self.keywordField.text = self.viewModel.keyword
        self.keywordField.delegate = self
        self.keywordField.accessibilityLabel = "搜尋地點或旅宿名稱"
        self.mascotView.loadGif(name: GifImageNames.shared.searchViewImageName)
        self.mascotView.isAccessibilityElement = false
        self.enableTapToDismissKeyboardOnBase()
        self.enableKeyboardAvoidanceOnBase(for: self.scrollView)
        self.configureSuggestions()
        self.searchEntryDidUpdate()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.viewModel.cancelLocation()
    }

    /// 最近五筆依新到舊單列水平捲動；熱門地區維持固定欄數填滿。
    private func configureSuggestions() {
        let entries = self.viewModel.recentSearches
        self.recentSection.isHidden = entries.isEmpty
        self.recentCapsules.delegate = self
        self.popularCapsules.delegate = self
        self.recentCapsules.configure(items: entries.map {
            HMSearchCapsuleItem(title: $0, keyword: $0)
        }, layout: .horizontal)
        self.popularCapsules.configure(items: self.viewModel.popularRegions.map {
            HMSearchCapsuleItem(title: $0.title, keyword: $0.rawValue)
        }, layout: .grid(columns: 4))
    }

    /// 同步輸入草稿，取消舊定位請求。
    @IBAction private func keywordChanged() {
        self.viewModel.setKeyword(self.keywordField.text ?? "")
    }

    /// 提交文字搜尋。
    @IBAction private func searchTapped() {
        self.viewModel.setKeyword(self.keywordField.text ?? "")
        self.viewModel.submitSearch()
    }

    /// 取得目前位置後搜尋周圍旅宿。
    @IBAction private func locationTapped() {
        self.view.endEditing(true)
        self.viewModel.requestLocation()
    }

}

// MARK: - 搜尋事件
extension HMExploreSearchViewController: HMExploreSearchViewModelDelegate, UITextFieldDelegate {
    /// 更新定位等待狀態，其他搜尋方式仍保持可用。
    func searchEntryDidUpdate() {
        self.locationButton.isEnabled = !self.viewModel.isLocating
        self.locationButton.configuration?.title = self.viewModel.isLocating ? "正在取得位置…" : "使用目前位置搜尋"
    }

    /// 回報條件，由探索頁決定結果與入口的轉場。
    func searchEntryDidSubmit(_ criteria: HMExploreSearchCriteria) {
        self.view.endEditing(true)
        self.delegate?.onSearchAction(self, criteria: criteria)
    }

    /// 顯示可恢復的輸入或定位錯誤。
    func searchEntryDidFail(_ message: String) {
        self.view.showToast(text: message)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        self.searchTapped()
        return true
    }
}

// MARK: - 膠囊操作
extension HMExploreSearchViewController: HMSearchCapsuleGroupViewDelegate {
    /// 將共用元件回報的查詢文字交給 ViewModel。
    func onCapsuleAction(_ item: HMSearchCapsuleItem) {
        self.viewModel.submitSuggestion(item.keyword)
    }
}
