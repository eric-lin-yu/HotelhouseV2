import UIKit

@MainActor
protocol HMCollectionSearchViewDelegate: AnyObject {
    func onSearchAction(_ keyword: String)
}

final class HMCollectionSearchView: UISearchBar {
    weak var searchDelegate: HMCollectionSearchViewDelegate?

    override func awakeFromNib() {
        super.awakeFromNib()
        self.delegate = self
        self.backgroundColor = .clear
        self.searchTextField.font = .preferredFont(forTextStyle: .body)
        self.searchTextField.adjustsFontForContentSizeCategory = true
        self.searchTextField.accessibilityLabel = "搜尋收藏"
        self.setImage(UIImage(named: "iconSearch")?.withRenderingMode(.alwaysTemplate), for: .search, state: .normal)
    }
}

// MARK: - UISearchBarDelegate
extension HMCollectionSearchView: UISearchBarDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        self.searchDelegate?.onSearchAction(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        self.resignFirstResponder()
    }
}
