import UIKit

@MainActor
protocol HMHotelNoteRatingTableViewCellDelegate: AnyObject {
    func onRatingAction(_ rating: Int)
}

final class HMHotelNoteRatingTableViewCell: UITableViewCell {
    @IBOutlet private var starButtons: [UIButton]!
    @IBOutlet private weak var hintLabel: UILabel!
    weak var delegate: HMHotelNoteRatingTableViewCellDelegate?

    /// 依 ViewModel 評分呈現星星；不在 Cell 另存評分狀態。
    func configure(with model: HMHotelNoteRatingCellModel) {
        let rating = model.rating
        for button in self.starButtons {
            let selected = button.tag <= (rating ?? 0)
            button.setImage(UIImage(systemName: "star.fill"), for: .normal)
            button.setPreferredSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 30), forImageIn: .normal)
            button.tintColor = selected ? .systemOrange : .tertiaryLabel
            button.accessibilityLabel = "評分 \(button.tag) 星"
            button.accessibilityValue = rating == button.tag ? "目前評分，再點一次取消" : nil
            button.accessibilityTraits = rating == button.tag ? [.button, .selected] : .button
        }
        self.hintLabel.text = rating.map { "我的評分：\($0) 星・再點一次可取消" } ?? "點星星評分，再點一次可取消"
    }

    /// 將所選星數交給頁面處理。
    @IBAction private func ratingTapped(_ sender: UIButton) {
        self.delegate?.onRatingAction(sender.tag)
    }
}
