import UIKit

@MainActor
protocol HMPhotoPreviewViewControllerDelegate: AnyObject {
    /// 使用者確認刪除照片，由來源頁處理資料異動。
    func onPhotoDeleteAction(id: String)
    /// 使用者將照片設為封面，由來源頁調整排序。
    func onPhotoSetCoverAction(id: String)
}

/// 通用單張照片預覽，不依賴筆記、收藏或資料庫。
final class HMPhotoPreviewViewController: HMBaseViewController {
    enum Action: Hashable {
        case delete
        case setCover
    }

    weak var delegate: HMPhotoPreviewViewControllerDelegate?
    private let photoID: String?
    @IBOutlet private weak var scrollView: UIScrollView!
    @IBOutlet private weak var imageView: UIImageView!
    @IBOutlet private weak var actionStack: UIStackView!
    @IBOutlet private weak var deleteButton: UIButton!
    @IBOutlet private weak var coverButton: UIButton!
    private let image: UIImage
    private let actions: Set<Action>
    private var previousSize: CGSize = .zero

    init(image: UIImage, photoID: String? = nil, actions: Set<Action> = [], title: String = "照片") {
        self.photoID = photoID
        self.image = image
        self.actions = actions
        super.init(nibName: HMPhotoPreviewViewController.className, bundle: nil)
        self.title = title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.imageView.image = self.image
        self.imageView.accessibilityLabel = self.title
        self.imageView.isAccessibilityElement = true
        self.scrollView.delegate = self
        self.scrollView.minimumZoomScale = 1
        self.scrollView.maximumZoomScale = 4
        self.deleteButton.isHidden = !self.actions.contains(.delete) || self.photoID == nil
        self.coverButton.isHidden = !self.actions.contains(.setCover) || self.photoID == nil
        self.actionStack.isHidden = self.actions.isEmpty || self.photoID == nil
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(self.toggleZoom))
        doubleTap.numberOfTapsRequired = 2
        self.scrollView.addGestureRecognizer(doubleTap)
        if self.navigationController?.viewControllers.first === self || self.navigationController == nil {
            self.navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if self.previousSize != self.scrollView.bounds.size {
            self.previousSize = self.scrollView.bounds.size
            self.scrollView.setZoomScale(1, animated: false)
        }
    }

    /// 雙擊切換原尺寸與放大預覽。
    @objc private func toggleZoom() {
        self.scrollView.setZoomScale(self.scrollView.zoomScale > 1 ? 1 : 2.5, animated: true)
    }

    /// 刪除前確認，實際異動交給 delegate。
    @IBAction private func deleteTapped(_ sender: UIButton) {
        guard self.actions.contains(.delete), let id = self.photoID else { return }
        HMCommonAlertManager.showAlert(title: "刪除照片", message: "確定要刪除這張照片嗎？",
            primaryButtonTitle: "刪除", primaryButtonStyle: .destructive,
            secondaryButtonTitle: "取消", primaryButtonAction: { [weak self] in
                guard let self else { return }
                self.delegate?.onPhotoDeleteAction(id: id)
                self.closePreview()
            })
    }

    /// 設為封面後返回來源頁。
    @IBAction private func coverTapped(_ sender: UIButton) {
        guard self.actions.contains(.setCover), let id = self.photoID else { return }
        self.delegate?.onPhotoSetCoverAction(id: id)
        self.closePreview()
    }

    /// 支援導覽堆疊與獨立呈現兩種入口。
    private func closePreview() {
        if let navigationController = self.navigationController, navigationController.viewControllers.first !== self {
            navigationController.popViewController(animated: true)
        } else {
            self.dismiss(animated: true)
        }
    }
}

extension HMPhotoPreviewViewController: UIScrollViewDelegate {
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { self.imageView }
}
