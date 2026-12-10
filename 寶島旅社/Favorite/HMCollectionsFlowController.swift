import UIKit

enum HMCollectionsMapEntrance {
    case close
    case note(Hotel)
    case details(Hotel)

    static let description = "HMCollectionsMapEntrance"
}

/// 管理收藏地圖與筆記導頁；由收藏首頁持有。
@MainActor
final class HMCollectionsFlowController: HMBaseFlowController {
    private weak var mapViewController: CollectionsMapViewController?
    private var isClosing = false
    private let hotelFlowController = HMHotelFlowController()

    /// 使用當下收藏快照開啟地圖，避免重複呈現或疊在其他 modal 上。
    /// - Parameters:
    ///   - collections: 目前列表資料與篩選狀態。
    ///   - source: 開啟地圖的收藏頁面。
    func start(collections: CollectionsViewModel, from source: UIViewController) {
        guard self.mapViewController == nil, !self.isClosing,
              source.viewIfLoaded?.window != nil,
              source.presentedViewController == nil,
              source.navigationController?.presentedViewController == nil,
              source.tabBarController?.presentedViewController == nil,
              !source.isBeingDismissed else { return }
        self.startWithViewController(vc: source)
        let controller = CollectionsMapViewController(viewModel: CollectionsMapViewModel(collections: collections))
        controller.flowDelegate = self
        let navigation = UINavigationController(rootViewController: controller)
        navigation.modalPresentationStyle = .fullScreen
        self.mapViewController = controller
        source.present(navigation, animated: true)
    }

    /// 讀取既有筆記或空白草稿後推入筆記頁，沿用筆記自動儲存流程。
    /// - Parameters:
    ///   - hotel: 使用者選取的收藏旅宿。
    ///   - realmManager: 收藏資料來源；無法開啟時顯示錯誤。
    ///   - source: 導頁來源，必須是目前導覽堆疊頂端。
    func startNote(hotel: Hotel, realmManager: RealmManager?, from source: UIViewController) {
        guard let navigationController = source.navigationController,
              navigationController.topViewController === source,
              navigationController.transitionCoordinator == nil,
              source.viewIfLoaded?.window != nil,
              source.presentedViewController == nil,
              navigationController.presentedViewController == nil,
              source.tabBarController?.presentedViewController == nil else { return }
        guard let realmManager else {
            HMCommonAlertManager.showError(title: "無法開啟筆記", message: "資料庫無法開啟，請稍後再試。")
            return
        }
        do {
            let note = try HMHotelNoteStore(realmManager: realmManager).fetchNote(hotelID: hotel.id)
            let controller = HMHotelNoteViewController(viewModel: HMHotelNoteViewModel(hotel: hotel, note: note,
                noteStore: HMHotelNoteStore(realmManager: realmManager),
                photoStore: HMNotePhotoStore(realmManager: realmManager)))
            controller.photoRoutingDelegate = self
            controller.hidesBottomBarWhenPushed = true
            source.view.endEditing(true)
            navigationController.pushViewController(controller, animated: true)
        } catch {
            HMCommonAlertManager.showError(title: "無法開啟筆記", message: error.localizedDescription)
        }
    }

    /// 僅關閉此流程建立的地圖，保留收藏頁與原本的 Tab Bar 狀態。
    private func closeMap() {
        guard !self.isClosing, let controller = self.mapViewController,
              let navigation = controller.navigationController, navigation.presentingViewController != nil,
              !controller.isBeingPresented, !controller.isBeingDismissed else { return }
        self.isClosing = true
        navigation.dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.mapViewController = nil
            self.stViewController = nil
            self.theNavigationController = nil
            self.isClosing = false
        }
    }
}

// MARK: - HMFlowControllerDelegate
extension HMCollectionsFlowController: HMFlowControllerDelegate {
    /// 接收收藏地圖的關閉事件。
    /// - Parameters:
    ///   - requestData: 型別化入口資料。
    ///   - vcClass: 來源頁面型別。
    func nextWithRequestData(requestData: [AnyHashable: Any], vcClass: AnyClass) {
        guard vcClass is CollectionsMapViewController.Type,
              let entrance = requestData[HMCollectionsMapEntrance.description] as? HMCollectionsMapEntrance else { return }
        switch entrance {
        case .close: self.closeMap()
        case .note(let hotel):
            guard let controller = self.mapViewController else { return }
            self.startNote(hotel: hotel, realmManager: RealmManager.shard, from: controller)
        case .details(let hotel):
            guard let controller = self.mapViewController else { return }
            self.hotelFlowController.start(entrance: .details(hotel), from: controller)
        }
    }

    /// 此流程為 modal，返回根頁等同關閉地圖。
    func popToRoot() { self.closeMap() }

    /// 此流程為 modal，返回等同關閉地圖。
    func back() { self.closeMap() }

    /// 結束收藏地圖流程。
    func exit() { self.closeMap() }
}

// MARK: - 收藏異動
extension HMCollectionsFlowController {
    /// 統一收藏／取消收藏入口；取消時提醒個人資料將一併刪除。
    /// removeOnly 避免收藏頁刪除操作誤新增；完成回呼僅在資料庫提交成功後執行。
    static func requestFavoriteChange(_ hotel: Hotel, realmManager: RealmManager?,
                                      removeOnly: Bool = false, completion: (() -> Void)? = nil) {
        guard let manager = realmManager else {
            HMCommonAlertManager.showError(title: "無法更新收藏", message: "資料庫無法開啟，請稍後再試。")
            return
        }
        if manager.isHotelFavorited(id: hotel.id) {
            HMCommonAlertManager.showAlert(title: "取消收藏",
                                           message: "確定要將 \(hotel.name) 從收藏中移除嗎？筆記、我的評分、照片與住宿資訊也會一併刪除，且無法復原。",
                                           primaryButtonTitle: "取消收藏",
                                           primaryButtonStyle: .destructive,
                                           secondaryButtonTitle: "保留",
                                           primaryButtonAction: {
                do {
                    try manager.deleteHotelFromRealm(hotel)
                } catch {
                    HMCommonAlertManager.showError(title: "取消收藏失敗", message: "資料未能刪除，請稍後再試。")
                    return
                }
                completion?()
                do {
                    try HMNotePhotoStore(realmManager: manager).removePendingPhotos()
                    UIApplication.shared.topWindow?.showToast(text: "已取消收藏")
                } catch {
                    UIApplication.shared.topWindow?.showToast(text: "已取消收藏，照片檔案將於下次清理")
                }
            })
        } else if !removeOnly {
            do {
                try manager.addHotelToRealm(hotel)
                completion?()
                UIApplication.shared.topWindow?.showToast(text: "收藏成功")
            } catch {
                HMCommonAlertManager.showError(title: "收藏失敗", message: "資料未能儲存，請稍後再試。")
            }
        }
    }
}


// MARK: - 筆記照片預覽
extension HMCollectionsFlowController: HMHotelNotePhotoRouting {
    /// 通用預覽只接收影像與選配操作，不持有筆記資料來源。
    func onPhotoPreviewAction(image: UIImage, photoID: String, actions: Set<HMPhotoPreviewViewController.Action>, delegate: HMPhotoPreviewViewControllerDelegate, from source: UIViewController) {
        guard let navigation = source.navigationController,
              navigation.topViewController === source, navigation.transitionCoordinator == nil else { return }
        let preview = HMPhotoPreviewViewController(image: image, photoID: photoID, actions: actions)
        preview.delegate = delegate
        preview.hidesBottomBarWhenPushed = true
        navigation.pushViewController(preview, animated: true)
    }
}
