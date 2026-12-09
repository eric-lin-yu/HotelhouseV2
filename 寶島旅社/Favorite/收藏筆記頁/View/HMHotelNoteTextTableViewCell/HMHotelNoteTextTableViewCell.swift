import UIKit

@MainActor
protocol HMHotelNoteTextTableViewCellDelegate: AnyObject {
    func onNoteTextAction(_ text: String)
    func onNoteHeightAction(_ cell: HMHotelNoteTextTableViewCell)
}

final class HMHotelNoteTextTableViewCell: UITableViewCell {
    @IBOutlet private weak var textView: UITextView!
    @IBOutlet private weak var placeholderLabel: UILabel!
    weak var delegate: HMHotelNoteTextTableViewCellDelegate?
    private var measuredHeight: CGFloat = 0

    override func awakeFromNib() {
        super.awakeFromNib()
        self.textView.delegate = self
        self.placeholderLabel.textColor = .placeholderText
        self.placeholderLabel.isAccessibilityElement = false
        
        self.textView.layer.cornerRadius = 12
        self.textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        self.textView.textContainer.lineFragmentPadding = 0
        self.textView.accessibilityLabel = "住宿筆記"
        
        let toolbar = UIToolbar()
        toolbar.items = [UIBarButtonItem(systemItem: .flexibleSpace),
                        UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(self.finishEditing))]
        toolbar.sizeToFit()
        self.textView.inputAccessoryView = toolbar
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.measuredHeight = self.textView.bounds.height
    }

    /// 配置文字；輸入期間不重設 text，避免破壞中文組字與游標。
    func configure(with model: HMHotelNoteTextCellModel) {
        let text = model.noteText
        if !self.textView.isFirstResponder && self.textView.text != text {
            self.textView.text = text
        }
        self.placeholderLabel.isHidden = !self.textView.text.isEmpty
    }

    /// 回傳輸入游標位置，供頁面在鍵盤顯示時維持可視。
    func caretRect(in view: UIView) -> CGRect? {
        guard self.textView.isFirstResponder, let range = self.textView.selectedTextRange else { return nil }
        return self.textView.convert(self.textView.caretRect(for: range.end), to: view)
    }

    /// 完成輸入並收起鍵盤。
    @objc private func finishEditing() {
        self.textView.resignFirstResponder()
    }
}

// MARK: - UITextViewDelegate
extension HMHotelNoteTextTableViewCell: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        self.placeholderLabel.isHidden = !textView.text.isEmpty
        self.delegate?.onNoteTextAction(textView.text)
        let height = max(180, ceil(textView.sizeThatFits(CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)).height))
        if abs(height - self.measuredHeight) > 0.5 {
            self.measuredHeight = height
            self.delegate?.onNoteHeightAction(self)
        }
    }
}
