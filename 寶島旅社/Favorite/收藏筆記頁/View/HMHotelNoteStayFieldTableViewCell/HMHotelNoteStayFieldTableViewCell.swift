import UIKit

@MainActor
protocol HMHotelNoteStayFieldTableViewCellDelegate: AnyObject {
    func onStayTextAction(_ text: String, field: HMHotelNoteViewModelCellType)
    func onStayDateAction(_ date: Date?)
    func onStayNightsAction(_ nights: Int)
}

final class HMHotelNoteStayFieldTableViewCell: UITableViewCell {
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var inputField: UITextField!
    @IBOutlet private weak var cardView: UIView!
    @IBOutlet private weak var mainRow: UIStackView!
    @IBOutlet private weak var nightsView: UIStackView!
    @IBOutlet private weak var optionsStack: UIStackView!
    @IBOutlet private weak var optionsScrollView: UIScrollView!
    @IBOutlet private weak var averageLabel: UILabel!
    private var nightsValue = 0
    @IBOutlet private weak var valueLabel: UILabel!
    @IBOutlet private weak var clearButton: UIButton!
    @IBOutlet private weak var errorLabel: UILabel!
    weak var delegate: HMHotelNoteStayFieldTableViewCellDelegate?
    private var field: HMHotelNoteViewModelCellType?
    private let datePicker = UIDatePicker()

    override func awakeFromNib() {
        super.awakeFromNib()
        self.datePicker.datePickerMode = .date
        self.datePicker.preferredDatePickerStyle = .wheels
        self.datePicker.locale = Locale(identifier: "zh_TW")
        self.datePicker.addTarget(self, action: #selector(self.dateChanged), for: .valueChanged)

        self.nightsView.backgroundColor = .tertiarySystemFill
        self.nightsView.layer.cornerRadius = 20
        self.nightsView.clipsToBounds = true
        self.inputField.borderStyle = .none
        self.inputField.layer.cornerRadius = 20
        self.inputField.layer.borderWidth = 1
        self.inputField.clipsToBounds = true
        self.inputField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 40))
        self.inputField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 40))
        self.inputField.leftViewMode = .always
        self.inputField.rightViewMode = .always
        self.valueLabel.textAlignment = .center
        self.averageLabel.textColor = .secondaryLabel
        self.inputField.delegate = self
        let toolbar = UIToolbar()
        toolbar.items = [UIBarButtonItem(systemItem: .flexibleSpace),
                        UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(self.finishEditing))]
        toolbar.sizeToFit()
        self.inputField.inputAccessoryView = toolbar
        self.errorLabel.textColor = .systemRed
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.inputField.layer.borderColor = UIColor.separator.cgColor
    }

    /// 設定可重用欄位，所有輸入內容由外部注入。
    func configure(with model: HMHotelNoteStayFieldCellModel) {
        let field = model.field
        let value = model.value
        let date = model.date
        let nights = model.nights
        let error = model.error
        let costMinorUnits = model.costMinorUnits
        self.field = field
        self.titleLabel.text = field.title
        self.inputField.accessibilityLabel = field.title
        let stacked = field == .room || field == .companion || self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        self.mainRow.axis = stacked ? .vertical : .horizontal
        self.mainRow.alignment = .fill
        self.cardView.backgroundColor = .secondarySystemGroupedBackground
        self.cardView.layer.cornerRadius = field == .companion ? 16 : 0
        self.cardView.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        self.inputField.isHidden = field == .nights || field == .companion
        self.nightsView.isHidden = field != .nights
        self.clearButton.isHidden = field != .date || date == nil
        self.clearButton.accessibilityLabel = "清除入住日期"
        self.valueLabel.text = value
        self.nightsValue = nights ?? 0
        self.inputField.textAlignment = stacked ? .left : .right
        self.inputField.backgroundColor = field == .date ? .tertiarySystemFill : .clear
        self.optionsScrollView.isHidden = field != .room && field != .companion
        self.configureOptions(field: field, value: value)
        self.averageLabel.isHidden = field != .cost || costMinorUnits == nil || nights == nil
        if let costMinorUnits, let nights, nights > 0 {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.maximumFractionDigits = 0
            let average = formatter.string(from: NSNumber(value: Double(costMinorUnits) / 100 / Double(nights))) ?? ""
            self.averageLabel.text = "約每晚 NT$" + average
        }
        if !self.inputField.isFirstResponder { self.inputField.text = value }
        self.inputField.placeholder = "選填"
        self.inputField.keyboardType = field == .cost ? .decimalPad : .default
        self.inputField.inputView = field == .date ? self.datePicker : nil
        self.datePicker.date = date ?? Date()
        self.errorLabel.text = error
        self.errorLabel.isHidden = error == nil
    }

    /// 更新輸入文字。
    @IBAction private func inputChanged(_ sender: UITextField) {
        guard let field, field != .date else { return }
        self.delegate?.onStayTextAction(sender.text ?? "", field: field)
    }

    /// 增減晚數；0 代表未填。
    @IBAction private func decreaseNights(_ sender: UIButton) {
        self.delegate?.onStayNightsAction(max(0, self.nightsValue - 1))
    }

    /// 晚數上限為 365。
    @IBAction private func increaseNights(_ sender: UIButton) {
        self.delegate?.onStayNightsAction(min(365, self.nightsValue + 1))
    }

    /// 呈現房型與同行者建議選項；點選目前項目可取消。
    private func configureOptions(field: HMHotelNoteViewModelCellType, value: String) {
        let titles = field == .room ? ["雙人房", "四人房", "家庭房", "和室"] :
            (field == .companion ? ["伴侶", "家人", "朋友", "獨旅"] : [])
        self.optionsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for title in titles {
            let button = UIButton(type: .system)
            var config = UIButton.Configuration.filled()
            
            config.title = title
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var attributes = attributes
                attributes.font = .systemFont(ofSize: 14)
                return attributes
            }
            config.cornerStyle = .fixed
            config.background.cornerRadius = 20
            config.baseBackgroundColor = value == title ? .sageGreen : UIColor.sageGreen.withAlphaComponent(0.12)
            config.baseForegroundColor = value == title ? .white : .sageGreen
            
            button.configuration = config
            button.accessibilityLabel = title
            button.accessibilityTraits = value == title ? [.button, .selected] : .button
            button.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.inputField.resignFirstResponder()
                self.delegate?.onStayTextAction(value == title ? "" : title, field: field)
            }, for: .touchUpInside)
            button.heightAnchor.constraint(equalToConstant: 40).isActive = true
            self.optionsStack.addArrangedSubview(button)
        }
    }

    /// 清除選填日期。
    @IBAction private func clearDate(_ sender: UIButton) {
        self.inputField.resignFirstResponder()
        self.delegate?.onStayDateAction(nil)
    }

    /// 回報日期選擇。
    @objc private func dateChanged() {
        self.delegate?.onStayDateAction(self.datePicker.date)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy/MM/dd"
        self.inputField.text = formatter.string(from: self.datePicker.date)
    }

    /// 日期未轉動時按完成也可選取目前日期。
    @objc private func finishEditing() {
        if self.field == .date { self.dateChanged() }
        self.inputField.resignFirstResponder()
    }
}

extension HMHotelNoteStayFieldTableViewCell: UITextFieldDelegate {
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        self.field != .date
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}
