import UIKit

@MainActor
protocol HMCollectionsHeaderViewDelegate: AnyObject {
    func onSearchAction(_ keyword: String)
    func onFilterAction(_ filter: HMCollectionFilter)
    func onHeaderLayoutAction()
}

/// 收藏列表的搜尋與篩選 section header；靜態 UI 與 constraints 由 XIB 維護。
final class HMCollectionsHeaderView: CustomView {
    @IBOutlet private weak var searchView: HMCollectionSearchView!
    @IBOutlet private weak var filtersView: HMCollectionFilterView!

    weak var delegate: HMCollectionsHeaderViewDelegate?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.setupViews()
    }

    /// 設定 XIB 載入後的控制項與事件。
    private func setupViews() {
        self.backgroundColor = .clear
        self.searchView.searchDelegate = self
        self.filtersView.delegate = self
        self.updateTextSize()
        self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (header: HMCollectionsHeaderView, _: UITraitCollection) in
            header.updateTextSize()
            header.delegate?.onHeaderLayoutAction()
        }
    }

    private var measuredWidth: CGFloat = 0

    override var intrinsicContentSize: CGSize {
        guard let content = self.subviews.first else { return super.intrinsicContentSize }
        let size = content.systemLayoutSizeFitting(CGSize(width: max(1, self.bounds.width), height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(size.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if self.measuredWidth != self.bounds.width {
            self.measuredWidth = self.bounds.width
            self.invalidateIntrinsicContentSize()
        }
    }

    /// 更新顯示資料，不覆寫搜尋輸入或膠囊捲動位置。
    func configure(filters: [HMCollectionFilterOption]) {
        self.filtersView.configure(options: filters)
        self.invalidateIntrinsicContentSize()
        self.setNeedsLayout()
    }

    /// 字級改變時重新計算膠囊與表頭高度。
    private func updateTextSize() {
        self.filtersView.invalidateIntrinsicContentSize()
        self.invalidateIntrinsicContentSize()
    }

}

// MARK: - 控制項事件
extension HMCollectionsHeaderView: HMCollectionSearchViewDelegate, HMCollectionFilterViewDelegate {
    /// 轉交搜尋輸入給頁面處理。
    func onSearchAction(_ keyword: String) {
        self.delegate?.onSearchAction(keyword)
    }

    /// 轉交膠囊選取，由 ViewModel 決定篩選規則。
    func onFilterAction(_ filter: HMCollectionFilter) {
        self.delegate?.onFilterAction(filter)
    }
}
