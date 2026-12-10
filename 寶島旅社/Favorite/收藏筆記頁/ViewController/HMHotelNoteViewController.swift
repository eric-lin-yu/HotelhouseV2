//
//  HMHotelNoteViewController.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/12/4.
//  Copyright © 2026 Eric Lin. All rights reserved.
//

import UIKit
import PhotosUI

@MainActor
protocol HMHotelNotePhotoRouting: AnyObject {
    func onPhotoPreviewAction(image: UIImage, photoID: String, actions: Set<HMPhotoPreviewViewController.Action>, delegate: HMPhotoPreviewViewControllerDelegate, from source: UIViewController)
}

final class HMHotelNoteViewController: HMBaseViewController {
    @IBOutlet private weak var tableView: UITableView!

    weak var photoRoutingDelegate: HMHotelNotePhotoRouting?

    private var rowsUpdateVersion = 0
    private var isFinalizingSave = false
    private var photoTask: Task<Void, Never>?
    private let viewModel: HMHotelNoteViewModel

    init(viewModel: HMHotelNoteViewModel) {
        self.viewModel = viewModel
        super.init(nibName: HMHotelNoteViewController.className, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.title = "筆記"

        self.viewModel.delegate = self
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "已自動儲存", style: .plain,
            target: self, action: #selector(self.retrySave))
        self.navigationItem.rightBarButtonItem?.isEnabled = false
        
        NotificationCenter.default.addObserver(self, selector: #selector(self.applicationDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification, object: nil)
        
        self.setBackgroundTheme(.saWhite)

        self.enableKeyboardAvoidanceOnBase(for: self.tableView, extraBottomInset: 20)
        NotificationCenter.default.addObserver(self, selector: #selector(self.inputDidBeginEditing),
            name: UITextField.textDidBeginEditingNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.inputDidBeginEditing),
            name: UITextView.textDidBeginEditingNotification, object: nil)
        self.loadStoredPhotos()
    }

    /// 鍵盤已開啟時切換輸入欄位，也要同步捲動。
    @objc private func inputDidBeginEditing(_ notification: Notification) {
        guard let input = notification.object as? UIView, input.isDescendant(of: self.tableView) else { return }
        self.refreshKeyboardAvoidanceOnBase()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.view.endEditing(true)
        self.saveBeforeLeaving()
        if self.isMovingFromParent || self.navigationController?.isBeingDismissed == true {
            self.photoTask?.cancel()
        }
    }

    deinit {
        self.photoTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }
}

// MARK: - UITableViewDataSource
extension HMHotelNoteViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        self.viewModel.numberOfRowsInSection()
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let rowModel = self.viewModel.rowModelAtIndexPath(indexPath),
              let cellType = HMHotelNoteViewModelCellType(rawValue: rowModel.cellType) else {
            return UITableViewCell()
        }

        switch cellType {
        case .rating:
            let cell = tableView.cellAutoIdentifier(HMHotelNoteRatingTableViewCell.self, indexPath: indexPath) as! HMHotelNoteRatingTableViewCell
            if let model = rowModel.cellModel as? HMHotelNoteRatingCellModel {
                cell.delegate = self
                cell.configure(with: model)
            }
            return cell
        case .photos:
            let cell = tableView.cellAutoIdentifier(HMHotelNotePhotosTableViewCell.self, indexPath: indexPath) as! HMHotelNotePhotosTableViewCell
            if let model = rowModel.cellModel as? HMHotelNotePhotosCellModel {
                cell.delegate = self
                cell.configure(with: model)
            }
            return cell
        case .note:
            let cell = tableView.cellAutoIdentifier(HMHotelNoteTextTableViewCell.self, indexPath: indexPath) as! HMHotelNoteTextTableViewCell
            if let model = rowModel.cellModel as? HMHotelNoteTextCellModel {
                cell.delegate = self
                cell.configure(with: model)
            }
            return cell
        case .tags:
            let cell = tableView.cellAutoIdentifier(HMHotelNoteTagsTableViewCell.self, indexPath: indexPath) as! HMHotelNoteTagsTableViewCell
            if let model = rowModel.cellModel as? HMHotelNoteTagsCellModel {
                cell.delegate = self
                cell.configure(with: model)
            }
            return cell
        case .staySummary:
            let cell = tableView.cellAutoIdentifier(HMHotelNoteStaySummaryTableViewCell.self, indexPath: indexPath) as! HMHotelNoteStaySummaryTableViewCell
            if let model = rowModel.cellModel as? HMHotelNoteStaySummaryCellModel {
                cell.delegate = self
                cell.configure(with: model)
            }
            return cell
        case .date, .nights, .cost, .room, .companion:
            let cell = tableView.cellAutoIdentifier(HMHotelNoteStayFieldTableViewCell.self, indexPath: indexPath) as! HMHotelNoteStayFieldTableViewCell
            if let model = rowModel.cellModel as? HMHotelNoteStayFieldCellModel {
                cell.delegate = self
                cell.configure(with: model)
            }
            return cell
        }
    }
}

// MARK: - UITableViewDelegate
extension HMHotelNoteViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = HMHotelNoteHeaderView()
        header.configure(title: self.viewModel.title, subtitle: self.viewModel.subtitle)
        return header
    }
}

// MARK: - 輸入事件
extension HMHotelNoteViewController: HMHotelNoteRatingTableViewCellDelegate, HMHotelNoteTextTableViewCellDelegate {
    /// 僅更新評分列，保留筆記輸入焦點。
    func onRatingAction(_ rating: Int) {
        self.viewModel.setRating(rating)
    }

    /// 打字只更新編輯狀態，不重新載入表格。
    func onNoteTextAction(_ text: String) {
        self.viewModel.setText(text)
    }

    /// 更新自適應高度而不重建 Cell，再將游標移至可視範圍。
    func onNoteHeightAction(_ cell: HMHotelNoteTextTableViewCell) {
        UIView.performWithoutAnimation {
            self.tableView.performBatchUpdates(nil)
            self.tableView.layoutIfNeeded()
        }
        self.refreshKeyboardAvoidanceOnBase()
    }
}

// MARK: - 標籤與住宿資訊
extension HMHotelNoteViewController: HMHotelNoteTagsTableViewCellDelegate, HMHotelNoteStaySummaryTableViewCellDelegate, HMHotelNoteStayFieldTableViewCellDelegate {
    /// 加入標籤後只更新膠囊內容。
    func onTagAddAction() {
        self.view.endEditing(true)
        HMCommonAlertManager.showTextInput(title: "新增標籤", placeholder: "輸入標籤名稱") { [weak self] text in
            guard let self else { return }
            self.viewModel.setTagInput(text)
            self.viewModel.setTagAdded()
        }
    }

    /// 移除指定膠囊。
    func onTagRemoveAction(_ tag: String) {
        self.viewModel.setTagRemoved(tag)
    }

    /// 保留輸入內容後插入或移除住宿欄位識別。
    func onStayExpansionAction() {
        self.view.endEditing(true)
        self.viewModel.setStayExpanded()
    }

    /// 更新欄位與摘要，不重新載入表格。
    func onStayTextAction(_ text: String, field: HMHotelNoteViewModelCellType) {
        self.viewModel.setStayText(text, field: field)
    }

    /// 更新入住日期及摘要。
    func onStayDateAction(_ date: Date?) {
        self.viewModel.setCheckInDate(date)
    }

    /// 更新晚數及摘要。
    func onStayNightsAction(_ nights: Int) {
        self.viewModel.setNights(nights)
    }
}

// MARK: - 照片操作
extension HMHotelNoteViewController: HMHotelNotePhotosTableViewCellDelegate {
    /// 以檔名讀取既有照片；取消或離開後不套用結果。
    private func loadStoredPhotos() {
        let ids = self.viewModel.photos.map(\.id)
        guard !ids.isEmpty else { return }
        self.viewModel.setPhotosLoading(true)
        self.photoTask = Task { [weak self] in
            for id in ids {
                let image = await HMNotePhotoStore.loadStoredImage(fileName: id)
                guard !Task.isCancelled else { return }
                self?.viewModel.setPhotoLoaded(id: id, image: image)
            }
            self?.viewModel.setPhotosLoading(false)
            self?.photoTask = nil
        }
    }

    /// 提供照片選取與拍照；相簿選取器不要求整個相簿的存取權限。
    func onPhotoAddAction() {
        guard !self.viewModel.isLoadingPhotos, self.viewModel.remainingPhotoCount > 0 else { return }
        self.view.endEditing(true)
        var options = [HMCommonAlertManager.Option(title: "從照片選取", action: { [weak self] in self?.showPhotoPicker() })]
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            options.append(HMCommonAlertManager.Option(title: "拍照", action: { [weak self] in self?.showCamera() }))
        }
        options.append(HMCommonAlertManager.Option(title: "取消", style: .cancel))
        HMCommonAlertManager.showAlert(title: "新增照片", actions: options)
    }

    /// 以穩定識別更新順序；CollectionView 自行完成目前的移動動畫。
    func onPhotoMoveAction(id: String, to index: Int) {
        self.viewModel.setPhotoMoved(id: id, to: index, updatesDisplay: false)
    }

    /// 由收藏 Coordinator 開啟通用預覽，僅注入此情境允許的操作。
    func onPhotoPreviewAction(id: String) {
        guard let photo = self.viewModel.photos.first(where: { $0.id == id }) else { return }
        guard let image = photo.image else {
            HMCommonAlertManager.showError(title: "無法讀取照片", message: "照片檔案不存在或無法解碼。")
            return
        }
        self.view.endEditing(true)
        let actions: Set<HMPhotoPreviewViewController.Action> = self.viewModel.photos.first?.id == id
            ? [.delete] : [.delete, .setCover]
        self.photoRoutingDelegate?.onPhotoPreviewAction(image: image, photoID: id, actions: actions, delegate: self, from: self)
    }

    /// 依剩餘名額開啟系統多選器，保持使用者的選取順序。
    private func showPhotoPicker() {
        guard self.presentedViewController == nil, self.view.window != nil, self.viewModel.remainingPhotoCount > 0 else { return }
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = self.viewModel.remainingPhotoCount
        config.selection = .ordered
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        self.present(picker, animated: true)
    }

    /// 僅在拍照入口詢問相機權限。
    private func showCamera() {
        HMPermissionHelper.automaticallyPermissionAuthorized(kind: .camera) { [weak self] authorized in
            guard authorized, let self, self.view.window != nil, self.presentedViewController == nil else { return }
            let picker = UIImagePickerController()
            picker.sourceType = .camera
            picker.delegate = self
            self.present(picker, animated: true)
        }
    }
}

// MARK: - 系統照片選取
extension HMHotelNoteViewController: PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }
        self.viewModel.setPhotosLoading(true)
        let providers = Array(results.prefix(self.viewModel.remainingPhotoCount)).map(\.itemProvider)
        self.photoTask = Task { [weak self] in
            var failures = 0
            for provider in providers {
                do {
                    let image = try await HMNotePhotoStore.loadImage(from: provider)
                    guard !Task.isCancelled else { return }
                    self?.viewModel.setPhotoAdded(image)
                } catch {
                    guard !Task.isCancelled else { return }
                    failures += 1
                }
            }
            self?.viewModel.setPhotosLoading(false)
            self?.photoTask = nil
            if failures > 0, self?.view.window != nil {
                HMCommonAlertManager.showError(title: "部分照片無法加入", message: "\(failures) 張照片讀取失敗，請重新選取。")
            }
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        guard let image = info[.originalImage] as? UIImage else { return }
        self.viewModel.setPhotosLoading(true)
        self.photoTask = Task { [weak self] in
            let prepared = await HMNotePhotoStore.prepareCameraImage(image)
            guard !Task.isCancelled else { return }
            self?.viewModel.setPhotoAdded(prepared)
            self?.viewModel.setPhotosLoading(false)
            self?.photoTask = nil
        }
    }
}

// MARK: - 照片預覽操作
extension HMHotelNoteViewController: HMPhotoPreviewViewControllerDelegate {
    /// 刪除指定照片並更新照片列。
    func onPhotoDeleteAction(id: String) {
        self.viewModel.setPhotoRemoved(id: id)
    }

    /// 將指定照片移至第一張作為封面，並更新照片列。
    func onPhotoSetCoverAction(id: String) {
        self.viewModel.setPhotoMoved(id: id, to: 0)
    }
}

// MARK: - ViewModel Delegate
extension HMHotelNoteViewController: HMHotelNoteViewModelDelegate {
    /// 待欄位展開／收合與高度計算完成後捲動，避免兩段動畫互相干擾。
    func hotelNoteRowsDidUpdate(inserted: [IndexPath], removed: [IndexPath], scrollTo: IndexPath) {
        self.rowsUpdateVersion += 1
        let version = self.rowsUpdateVersion
        self.tableView.performBatchUpdates {
            self.tableView.deleteRows(at: removed, with: .fade)
            self.tableView.insertRows(at: inserted, with: .fade)
        } completion: { [weak self] finished in
            guard let self, finished, version == self.rowsUpdateVersion,
                  scrollTo.row < self.tableView.numberOfRows(inSection: scrollTo.section) else { return }
            self.tableView.layoutIfNeeded()
            self.tableView.scrollToRow(at: scrollTo, at: .bottom, animated: true)
        }
    }

    /// 原地配置可見列，避免文字輸入時替換 Cell 或中斷游標。
    func hotelNoteContentDidUpdate(indexes: [IndexPath], updatesHeight: Bool) {
        UIView.performWithoutAnimation {
            self.tableView.reconfigureRows(at: indexes)
            if updatesHeight {
                self.tableView.performBatchUpdates(nil)
            }
        }
    }
}

// MARK: - 儲存狀態
extension HMHotelNoteViewController {
    /// 顯示自動儲存結果，僅失敗時開放手動重試。
    func hotelNoteSaveStateDidUpdate(message: String, failed: Bool) {
        self.navigationItem.rightBarButtonItem?.title = message
        self.navigationItem.rightBarButtonItem?.isEnabled = failed
    }

    /// 使用者主動重試尚未提交的編輯。
    @objc private func retrySave() {
        self.view.endEditing(true)
        self.saveBeforeLeaving()
    }

    /// 切入背景前提交編輯，與離頁共用同一條序列化儲存流程。
    @objc private func applicationDidEnterBackground() {
        self.view.endEditing(true)
        self.saveBeforeLeaving()
    }

    /// 保留頁面直到最後一筆儲存完成；失敗提供重試，避免離頁後錯誤無人接收。
    private func saveBeforeLeaving() {
        guard !self.isFinalizingSave else { return }
        self.isFinalizingSave = true
        let backgroundID = UIApplication.shared.beginBackgroundTask(withName: "儲存旅宿筆記")
        Task {
            defer {
                self.isFinalizingSave = false
                if backgroundID != .invalid { UIApplication.shared.endBackgroundTask(backgroundID) }
            }
            do {
                try await self.viewModel.flushPendingSave()
            } catch {
                HMCommonAlertManager.showAlert(title: "筆記尚未儲存", message: error.localizedDescription,
                    primaryButtonTitle: "重試", secondaryButtonTitle: "關閉",
                    primaryButtonAction: { self.saveBeforeLeaving() })
            }
        }
    }
}
