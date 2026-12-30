import UIKit
import ImageIO

@MainActor
protocol CollectionsTableViewCellDelegate: AnyObject {
    func onDeleteAction(hotel: Hotel)
    func onEditNoteAction(hotel: Hotel)
    func onDetailsAction(hotel: Hotel)
}

/// 收藏卡片僅呈現快照與回報操作；靜態版面由 XIB 管理。
final class CollectionsTableViewCell: UITableViewCell {
    @IBOutlet private weak var cardView: UIView!
    @IBOutlet private weak var hotelTitleLabel: UILabel!
    @IBOutlet private weak var hotelImageView: UIImageView!
    @IBOutlet private weak var metadataLabel: UILabel!
    @IBOutlet private weak var ratingLabel: UILabel!
    @IBOutlet private weak var previewLabel: UILabel!
    @IBOutlet private weak var tagsLabel: UILabel!
    @IBOutlet private weak var detailsButton: UIButton!
    @IBOutlet private weak var noteButton: UIButton!
    @IBOutlet private weak var moreButton: UIButton!

    weak var delegate: CollectionsTableViewCellDelegate?
    private var hotel: Hotel?
    private var imageTask: Task<Void, Never>?
    private var imageRequestID = UUID()
    private let dashedBorder = CAShapeLayer()

    override func awakeFromNib() {
        super.awakeFromNib()
        self.selectionStyle = .none
        self.backgroundColor = .clear

        self.cardView.backgroundColor = .secondarySystemGroupedBackground
        self.cardView.layer.cornerRadius = 18
        self.hotelImageView.layer.cornerRadius = 12
        self.hotelImageView.clipsToBounds = true
        self.hotelTitleLabel.font = .preferredFont(forTextStyle: .headline)
        self.metadataLabel.font = .preferredFont(forTextStyle: .caption1)
        self.ratingLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.previewLabel.font = .preferredFont(forTextStyle: .body)
        self.tagsLabel.font = .preferredFont(forTextStyle: .caption1)
        for label in [self.hotelTitleLabel, self.metadataLabel, self.ratingLabel, self.previewLabel, self.tagsLabel] {
            label?.adjustsFontForContentSizeCategory = true
        }
        self.metadataLabel.textColor = .secondaryLabel
        self.tagsLabel.textColor = .secondaryLabel
        self.ratingLabel.textColor = .label
        self.previewLabel.textColor = .secondaryLabel
        self.moreButton.setTitle(nil, for: .normal)
        self.moreButton.setImage(UIImage(named: "ic_ellipsis")?.withRenderingMode(.alwaysTemplate), for: .normal)
        self.moreButton.accessibilityLabel = "收藏選單"
        self.moreButton.showsMenuAsPrimaryAction = true
        var details = UIButton.Configuration.plain()
        details.title = "詳細資料 ›"
        details.contentInsets = .zero

        self.detailsButton.configuration = details
        self.detailsButton.contentHorizontalAlignment = .leading
        self.dashedBorder.fillColor = UIColor.clear.cgColor
        self.dashedBorder.lineWidth = 1
        self.dashedBorder.lineDashPattern = [5, 4]
        self.noteButton.layer.addSublayer(self.dashedBorder)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.contentView.layoutIfNeeded()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.dashedBorder.frame = self.noteButton.bounds
        self.dashedBorder.path = UIBezierPath(roundedRect: self.noteButton.bounds.insetBy(dx: 1, dy: 1),
                                             cornerRadius: 12).cgPath
        let noteColor = self.noteButton.configuration?.baseForegroundColor ?? .systemOrange
        self.dashedBorder.strokeColor = noteColor.resolvedColor(with: self.traitCollection).cgColor
        CATransaction.commit()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        self.imageTask?.cancel()
        self.imageTask = nil
        self.imageRequestID = UUID()
        self.hotel = nil
        self.delegate = nil
        self.hotelImageView.image = nil
        self.moreButton.menu = nil
    }

    deinit { self.imageTask?.cancel() }

    /// 呈現收藏快照，依筆記狀態同步新增或編輯按鈕的顏色與邊框。
    func configure(with model: CollectionsTableViewCellModel) {
        self.hotel = model.hotel
        self.hotelTitleLabel.text = model.titleText
        self.metadataLabel.text = model.subTitleText
        self.ratingLabel.text = model.ratingText
        self.ratingLabel.accessibilityLabel = model.ratingAccessibilityLabel
        self.previewLabel.text = model.previewText
        self.previewLabel.isHidden = model.previewText.isEmpty
        self.tagsLabel.text = model.tagsText
        self.tagsLabel.isHidden = model.tagsText.isEmpty

        var note = UIButton.Configuration.plain()
        note.title = model.noteTitle
        note.subtitle = model.noteSubtitle
        let noteColor: UIColor = model.hasNote ? .sageGreen : .systemOrange
        note.baseForegroundColor = noteColor
        note.background.backgroundColor = noteColor.withAlphaComponent(0.06)
        note.background.cornerRadius = 12
        note.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
        note.titleAlignment = .center
        
        self.noteButton.setTitle(nil, for: .normal)
        self.noteButton.configuration = note
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.dashedBorder.lineDashPattern = model.hasNote ? nil : [5, 4]
        self.dashedBorder.strokeColor = noteColor.resolvedColor(with: self.traitCollection).cgColor
        CATransaction.commit()
        self.setNeedsLayout()
        self.noteButton.accessibilityLabel = model.noteAccessibilityLabel
        
        self.moreButton.accessibilityLabel = model.menuAccessibilityLabel
        self.moreButton.menu = UIMenu(children: [
            UIAction(title: "取消收藏", image: UIImage(named: "ic_trash")?.withRenderingMode(.alwaysTemplate), attributes: .destructive) { [weak self] _ in
                guard let self, let hotel = self.hotel else { return }
                self.delegate?.onDeleteAction(hotel: hotel)
            }
        ])
        self.loadCover(localURL: model.localCoverURL, remoteURL: model.remoteCoverURL)
    }

    /// 每次更新取消舊工作並比對識別碼，避免圖片回應覆蓋已重用的卡片。
    private func loadCover(localURL: URL?, remoteURL: String?) {
        self.imageTask?.cancel()
        let requestID = UUID()
        self.imageRequestID = requestID
        self.hotelImageView.image = UIImage(named: "ic_error")
        self.imageTask = Task { [weak self] in
            var image: UIImage?
            if let localURL {
                image = await Task.detached { Self.localThumbnail(at: localURL) }.value
            }
            guard !Task.isCancelled else { return }
            if image == nil, let remoteURL {
                // 沿用既有網路圖片快取，但不讓 loader 直接修改可重用的 imageView。
                let loader = UIImageView()
                image = await loader.loadImage(from: remoteURL)
            }
            guard !Task.isCancelled, let self, self.imageRequestID == requestID else { return }
            self.hotelImageView.image = image ?? UIImage(named: "ic_error")
        }
    }

    /// 在背景讀取有限尺寸縮圖，避免解碼整張個人照片。
    nonisolated private static func localThumbnail(at url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 240
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// 回報筆記入口。
    @IBAction private func editNoteAction(_ sender: UIButton) {
        guard let hotel = self.hotel else { return }
        self.delegate?.onEditNoteAction(hotel: hotel)
    }

    /// 回報旅宿詳細資料入口。
    @IBAction private func moreInfoAction(_ sender: UIButton) {
        guard let hotel = self.hotel else { return }
        self.delegate?.onDetailsAction(hotel: hotel)
    }
}
