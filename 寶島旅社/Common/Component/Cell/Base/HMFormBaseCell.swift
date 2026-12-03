//
//  SAFormBaseCell.swift
//  talkodFrontend
//
//  Created by OpenAI Codex on 2026/4/20.
//

import UIKit

class HMFormBaseCell: UITableViewCell {
    
    var model: HMCommonCellModel?
    
    func setupState() {
        guard let model else { return }
        
        switch model.state {
        case .normal:
            self.setupNormalState()
        case .warning:
            self.setupWarningState()
        case .error:
            self.setupErrorState()
        case .disable, .disableAndWarning, .focus:
            break
        }
    }
    
    func setupNormalState() {
        fatalError("Must Override")
    }
    
    func setupWarningState() {
        fatalError("Must Override")
    }
    
    func setupErrorState() {
        fatalError("Must Override")
    }

    /// 根據傳入的狀態更新輸入組件的視覺樣式與交互行為
    /// - Parameters:
    ///   - state: 組件目前的狀態（正常、警告、錯誤、聚焦、禁用等）
    ///   - containerView: 承載輸入框的外層容器（用來更換邊框顏色或背景）
    ///   - textField: 輸入框本體
    ///   - errorLabel: 顯示錯誤訊息的標籤
    ///   - disabledControls: 其他需要連動切換可用狀態的控制項（如：送出按鈕、重送按鈕）
    func applyInputState(_ state: HMInputComponentState,
                         containerView: UIView,
                         textField: UITextField,
                         errorLabel: UILabel,
                         disabledControls: [UIControl] = []) {
        switch state {
        case .normal, .warning:
            self.setupNormalState()
            textField.isEnabled = true
            disabledControls.forEach { $0.isEnabled = true }
        case .error:
            self.setupErrorState()
            textField.isEnabled = true
            disabledControls.forEach { $0.isEnabled = true }
        case .focus:
            errorLabel.isHidden = true
            textField.isEnabled = true
            containerView.backgroundColor = UIColor.black000000Alpha12
            containerView.layer.borderWidth = 1
            containerView.layer.borderColor = UIColor.yellowFFB400.cgColor
            disabledControls.forEach { $0.isEnabled = true }
        case .disable, .disableAndWarning:
            self.setupNormalState()
            textField.isEnabled = false
            disabledControls.forEach { $0.isEnabled = false }
        }
    }
}
