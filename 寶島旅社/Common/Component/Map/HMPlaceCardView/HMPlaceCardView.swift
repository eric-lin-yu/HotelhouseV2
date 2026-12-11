import UIKit

/// 完整共用卡片：靜態呈現由 XIB 維護，操作列透過型別化動作配置。
final class HMPlaceCardView: CustomView {
    @IBOutlet private weak var hotelImageView: UIImageView!
    @IBOutlet private weak var nameLabel: UILabel!
    @IBOutlet private weak var addressLabel: UILabel!
    @IBOutlet private weak var distanceLabel: UILabel!
    @IBOutlet private weak var ratingLabel: UILabel!
    @IBOutlet private weak var previewLabel: UILabel!
    @IBOutlet private weak var photoCountLabel: UILabel!
    @IBOutlet private weak var previewStack: UIStackView!
    @IBOutlet private weak var actionView: HMPlaceCardActionView!

    weak var delegate: HMPlaceCardActionViewDelegate? {
        didSet { self.actionView.actionDelegate = self.delegate }
    }

    private var imageTask: Task<Void, Never>?
    private var requestID = UUID()

    deinit { self.imageTask?.cancel() }

    /// 綁定卡片資料與操作插槽；圖片識別碼防止重用時顯示舊封面。
    func configure(with model: HMHotelMapCellModel) {
        self.nameLabel.text = model.titleText
        self.addressLabel.text = model.subTitleText
        self.distanceLabel.text = model.distanceText
        self.ratingLabel.text = model.ratingText
        self.previewLabel.text = model.previewText
        self.photoCountLabel.text = model.photoCountText
        self.ratingLabel.isHidden = !model.showsPersonalSummary
        self.previewStack.isHidden = !model.showsPersonalSummary
        self.actionView.configure(with: model.actions)
        self.imageTask?.cancel()
        let id = UUID()
        self.requestID = id
        self.hotelImageView.image = UIImage(named: "iconError")
        self.imageTask = Task { [weak self] in
            let image = await HMCollectionCoverLoader.load(localURL: model.localCoverURL, remoteURL: model.remoteCoverURL)
            guard !Task.isCancelled, let self, self.requestID == id else { return }
            self.hotelImageView.image = image
        }
    }

    /// 重用時取消圖片與清除事件來源，不重建 XIB。
    func reset() {
        self.imageTask?.cancel()
        self.imageTask = nil
        self.requestID = UUID()
        self.hotelImageView.image = nil
        self.actionView.configure(with: [])
        self.delegate = nil
    }

    /// 路線狀態不觸發封面重新載入。
    func updateRoute(isLoading: Bool, hasRoute: Bool) {
        self.actionView.updateRoute(isLoading: isLoading, hasRoute: hasRoute)
    }

    /// 定位回報只更新距離文字。
    func updateDistance(_ text: String) {
        self.distanceLabel.text = text
    }
}
