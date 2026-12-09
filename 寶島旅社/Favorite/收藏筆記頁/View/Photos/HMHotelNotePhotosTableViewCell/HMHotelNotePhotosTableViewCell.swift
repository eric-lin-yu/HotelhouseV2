import UIKit

@MainActor
protocol HMHotelNotePhotosTableViewCellDelegate: AnyObject {
    func onPhotoAddAction()
    func onPhotoPreviewAction(id: String)
    func onPhotoMoveAction(id: String, to index: Int)
}

final class HMHotelNotePhotosTableViewCell: UITableViewCell {
    @IBOutlet private weak var collectionView: UICollectionView!
    @IBOutlet private weak var countLabel: UILabel!
    @IBOutlet private weak var loadingIndicator: UIActivityIndicatorView!
    weak var delegate: HMHotelNotePhotosTableViewCellDelegate?
    private var photos: [HMHotelNotePhoto] = []
    private var isLoading = false
    private var isMoving = false

    override func awakeFromNib() {
        super.awakeFromNib()
        self.collectionView.dataSource = self
        self.collectionView.delegate = self
        self.collectionView.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(self.handleLongPress(_:))))
    }

    /// 只更新照片列，不重建外層表格 snapshot。
    func configure(with model: HMHotelNotePhotosCellModel) {
        let photos = model.photos
        let isLoading = model.isLoading
        if self.isMoving {
            self.collectionView.cancelInteractiveMovement()
            self.isMoving = false
        }
        self.photos = photos
        self.isLoading = isLoading
        self.countLabel.text = "\(photos.count) / 9"
        isLoading ? self.loadingIndicator.startAnimating() : self.loadingIndicator.stopAnimating()
        self.collectionView.reloadData()
    }

    /// 長按照片進入原生互動排序；新增格不可拖動。
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        let point = gesture.location(in: self.collectionView)
        switch gesture.state {
        case .began:
            guard !self.isLoading, let index = self.collectionView.indexPathForItem(at: point), index.item > 0 else { return }
            self.isMoving = self.collectionView.beginInteractiveMovementForItem(at: index)
        case .changed:
            if self.isMoving { self.collectionView.updateInteractiveMovementTargetPosition(point) }
        case .ended:
            if self.isMoving { self.collectionView.endInteractiveMovement() }
            self.isMoving = false
        default:
            if self.isMoving { self.collectionView.cancelInteractiveMovement() }
            self.isMoving = false
        }
    }

    /// 排序後就地更新封面與無障礙操作，避免中斷 UIKit 的移動動畫。
    private func refreshVisiblePhotos() {
        for index in self.collectionView.indexPathsForVisibleItems {
            guard index.item > 0, self.photos.indices.contains(index.item - 1),
                  let cell = self.collectionView.cellForItem(at: index) as? HMHotelNotePhotoCollectionViewCell else { continue }
            self.configurePhotoCell(cell, index: index.item - 1)
        }
    }

    /// 提供 VoiceOver 使用者不需拖曳的排序操作。
    private func configurePhotoCell(_ cell: HMHotelNotePhotoCollectionViewCell, index: Int) {
        let photo = self.photos[index]
        cell.configure(photo: photo, isCover: index == 0, position: index + 1)
        cell.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "設為封面") { [weak self] _ in
                self?.movePhotoAccessibly(id: photo.id, to: 0) ?? false
            },
            UIAccessibilityCustomAction(name: "往後移") { [weak self] _ in
                guard let self, let current = self.photos.firstIndex(where: { $0.id == photo.id }) else { return false }
                return self.movePhotoAccessibly(id: photo.id, to: current + 1)
            }
        ]
    }

    /// 以識別值調整照片位置，再通知 ViewModel。
    private func movePhotoAccessibly(id: String, to target: Int) -> Bool {
        guard !self.isLoading, self.photos.indices.contains(target),
              let source = self.photos.firstIndex(where: { $0.id == id }) else { return false }
        self.photos.insert(self.photos.remove(at: source), at: target)
        self.delegate?.onPhotoMoveAction(id: id, to: target)
        self.collectionView.reloadData()
        return true
    }
}

// MARK: - UICollectionView
extension HMHotelNotePhotosTableViewCell: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        self.photos.count + 1
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if indexPath.item == 0 {
            guard let cell = collectionView.cellAutoIdentifier(HMHotelNoteAddPhotoCollectionViewCell.self, indexPath: indexPath) as? HMHotelNoteAddPhotoCollectionViewCell else { return UICollectionViewCell() }
            cell.configure(isEnabled: self.photos.count < HMHotelNoteViewModel.maximumPhotos && !self.isLoading, isLoading: self.isLoading)
            return cell
        }
        guard let cell = collectionView.cellAutoIdentifier(HMHotelNotePhotoCollectionViewCell.self, indexPath: indexPath) as? HMHotelNotePhotoCollectionViewCell else { return UICollectionViewCell() }
        self.configurePhotoCell(cell, index: indexPath.item - 1)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard !self.isLoading else { return }
        if indexPath.item == 0 {
            guard self.photos.count < HMHotelNoteViewModel.maximumPhotos else { return }
            self.delegate?.onPhotoAddAction()
        } else {
            self.delegate?.onPhotoPreviewAction(id: self.photos[indexPath.item - 1].id)
        }
    }

    func collectionView(_ collectionView: UICollectionView, canMoveItemAt indexPath: IndexPath) -> Bool {
        !self.isLoading && indexPath.item > 0
    }

    func collectionView(_ collectionView: UICollectionView, targetIndexPathForMoveFromItemAt originalIndexPath: IndexPath, toProposedIndexPath proposedIndexPath: IndexPath) -> IndexPath {
        IndexPath(item: max(1, proposedIndexPath.item), section: 0)
    }

    func collectionView(_ collectionView: UICollectionView, moveItemAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard sourceIndexPath.item > 0, destinationIndexPath.item > 0 else { return }
        let photo = self.photos.remove(at: sourceIndexPath.item - 1)
        self.photos.insert(photo, at: destinationIndexPath.item - 1)
        self.delegate?.onPhotoMoveAction(id: photo.id, to: destinationIndexPath.item - 1)
        DispatchQueue.main.async { [weak self] in self?.refreshVisiblePhotos() }
    }
}
