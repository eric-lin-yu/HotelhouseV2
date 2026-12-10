import UIKit

@MainActor
protocol HMHotelMapCellDelegate: AnyObject {
    func onMapNavigationAction(hotel: Hotel, sourceView: UIView)
    func onMapNoteAction(hotel: Hotel)
    func onMapDetailsAction(hotel: Hotel)
}

final class HotelMapCollectionViewCell: UICollectionViewCell {
    @IBOutlet private weak var containerView: UIView!
    @IBOutlet private weak var hotelImageView: UIImageView!
    @IBOutlet private weak var nameLabel: UILabel!
    @IBOutlet private weak var addressLabel: UILabel!
    @IBOutlet private weak var distanceLabel: UILabel!
    @IBOutlet private weak var ratingLabel: UILabel!
    @IBOutlet private weak var previewLabel: UILabel!
    @IBOutlet private weak var photoCountLabel: UILabel!
    @IBOutlet private weak var noteButton: UIButton!
    
    weak var delegate: HMHotelMapCellDelegate?
    
    private var hotel: Hotel?
    private var imageTask: Task<Void, Never>?
    private var requestID = UUID()

    override func awakeFromNib() {
        super.awakeFromNib()
        self.containerView.layer.cornerRadius = 18
        self.containerView.layer.borderWidth = 0.5
        self.containerView.layer.borderColor = UIColor.separator.cgColor
        self.hotelImageView.layer.cornerRadius = 10
        self.hotelImageView.clipsToBounds = true
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        self.imageTask?.cancel()
        self.requestID = UUID()
        self.hotel = nil
        self.delegate = nil
        self.hotelImageView.image = nil
    }

    deinit { self.imageTask?.cancel() }

    /// 呈現 ViewModel 已整理的個人收藏資料，圖片載入以識別碼防止重用錯置。
    func configure(with model: HMHotelMapCellModel) {
        self.hotel = model.hotel
        self.nameLabel.text = model.titleText
        self.addressLabel.text = model.subTitleText
        self.distanceLabel.text = model.distanceText
        self.ratingLabel.text = model.ratingText
        self.previewLabel.text = model.previewText
        self.photoCountLabel.text = model.photoCountText
        self.noteButton.setTitle(model.noteTitle, for: .normal)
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

    /// 定位回報只刷新距離，不重新載入封面與卡片內容。
    func updateDistance(_ text: String) {
        self.distanceLabel.text = text
    }

    /// 開啟導航選單。
    @IBAction private func navigate(_ sender: UIButton) {
        guard let hotel = self.hotel else { return }
        self.delegate?.onMapNavigationAction(hotel: hotel, sourceView: sender)
    }
    /// 開啟筆記。
    @IBAction private func editNote(_ sender: UIButton) {
        guard let hotel = self.hotel else { return }
        self.delegate?.onMapNoteAction(hotel: hotel)
    }
    /// 開啟詳細資訊。
    @IBAction private func details(_ sender: UIButton) {
        guard let hotel = self.hotel else { return }
        self.delegate?.onMapDetailsAction(hotel: hotel)
    }
}
