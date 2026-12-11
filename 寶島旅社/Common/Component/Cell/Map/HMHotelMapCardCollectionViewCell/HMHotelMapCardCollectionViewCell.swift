import UIKit

@MainActor
protocol HMHotelMapCellDelegate: AnyObject {
    /// 回報卡片的明確操作與對應旅宿，避免以按鈕位置或標題決定行為。
    func onMapCardAction(_ action: HMPlaceCardAction, hotel: Hotel, sourceView: UIView)
}

final class HMHotelMapCardCollectionViewCell: UICollectionViewCell {
    @IBOutlet private weak var cardView: HMPlaceCardView!
    weak var delegate: HMHotelMapCellDelegate?
    private var hotel: Hotel?

    override func prepareForReuse() {
        super.prepareForReuse()
        self.hotel = nil
        self.delegate = nil
        self.cardView.reset()
    }

    /// 綁定旅宿資料，共用卡片負責內容與操作列呈現。
    func configure(with model: HMHotelMapCellModel) {
        self.hotel = model.hotel
        self.cardView.delegate = self
        self.cardView.configure(with: model)
    }

    /// 局部更新路線狀態。
    func updateRoute(isLoading: Bool, hasRoute: Bool) {
        self.cardView.updateRoute(isLoading: isLoading, hasRoute: hasRoute)
    }

    /// 局部更新距離。
    func updateDistance(_ text: String) {
        self.cardView.updateDistance(text)
    }
}

// MARK: - 卡片操作
extension HMHotelMapCardCollectionViewCell: HMPlaceCardActionViewDelegate {
    /// 轉交操作，不持有 ViewModel 或服務。
    func onPlaceCardAction(_ action: HMPlaceCardAction, sourceView: UIView) {
        guard let hotel = self.hotel else { return }
        self.delegate?.onMapCardAction(action, hotel: hotel, sourceView: sourceView)
    }
}
