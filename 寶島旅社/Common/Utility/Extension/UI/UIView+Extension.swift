//  Created by Eric Lin  on 2019/11/1.
//  Copyright © 2019 Eric Lin . All rights reserved.
//

import UIKit

extension UIView {
    private static let blurViewTag = 999_999

    /// View add 邊框
    func addRoundBorder(cornerRadius: CGFloat = 15, 
                        borderWidth: CGFloat = 1,
                        borderColor: UIColor = .black,
                        backgroundColor: UIColor = .white) {
        layer.cornerRadius = cornerRadius
        layer.masksToBounds = true
        layer.borderWidth = borderWidth
        layer.borderColor = borderColor.cgColor
        self.backgroundColor = backgroundColor
    }
    
    /// 移除 View 邊框
    func removeRoundBorder() {
        self.layer.borderWidth = 0
        self.layer.borderColor = nil
        self.layer.cornerRadius = 0
        self.layer.masksToBounds = false
        self.backgroundColor = .clear
    }
    
    public class func loadViewFromNib<T: UIView>(viewType: T.Type) -> T {
        return Bundle.main.loadNibNamed(String(describing: viewType), owner: nil, options: nil)?.first as! T
    }
    
    public class func loadViewFromNib() -> Self {
        return loadViewFromNib(viewType: self)
    }
    
    func setBackgroundGradient(gradientColors: [CGColor]) {
        setBackgroundGradient(gradientColors: gradientColors, frame: self.bounds)
    }
    
    func setBackgroundGradient(gradientColors: [CGColor], frame: CGRect) {
        let gradientLayer = CAGradientLayer()
        gradientLayer.frame = frame
        gradientLayer.colors = gradientColors
        self.layer.insertSublayer(gradientLayer, at: 0)
    }
    
    /// 顯示帶有指定文字、圓角半徑、標籤文字大小和垂直內邊距的 Toast 訊息。
    ///
    /// - Parameters:
    ///   - text: 要在 Toast 中顯示的文字。
    ///   - cornerRadius: Toast 視圖的圓角半徑。
    ///   - labelTextSize: Toast 中文本標籤的字型大小。
    ///   - verticalPadding: Toast 標籤的垂直內邊距（上下）。
    func showToast(text: String, cornerRadius: Double = 5.0, labelTextSize: CGFloat = 15.0, verticalPadding: CGFloat = 16.0) {
        hideToast()
        
        let rect = UIScreen.main.bounds
        let textSize = text.sizeOfString(usingFont: UIFont.systemFont(ofSize: labelTextSize))
        let labelWidth = textSize.width + 21.0 * 2
        let labelHeight = textSize.height + verticalPadding * 2
        
        let toastLabel = ToastLabel(frame: CGRect(x: (rect.width - labelWidth) / 2.0,
                                                  y: (rect.height - labelHeight - 44.0) / 2.0,
                                                  width: labelWidth,
                                                  height: labelHeight))
        toastLabel.text = text
        toastLabel.toastCornerRadius = CGFloat(cornerRadius)
        toastLabel.labelTextSize = labelTextSize

        addSubview(toastLabel)
        
        UIView.animate(withDuration: 2.0, delay: 2.0, animations: {
            toastLabel.alpha = 0.0
        }, completion: { complete in
            toastLabel.removeFromSuperview()
        })
    }

    
    func hideToast() {
        for view in self.subviews {
            if view is ToastLabel {
                view.removeFromSuperview()
            }
        }
    }
    
    /// 左右震動動畫（用於錯誤提醒）
    func shake(count: Float = 3, for duration: TimeInterval = 0.3, withTranslation translation: CGFloat = 8) {
        // 1. 視覺上的震動
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.repeatCount = count
        animation.duration = duration / TimeInterval(animation.repeatCount)
        animation.values = [-translation, translation]
        animation.autoreverses = true
        self.layer.add(animation, forKey: "shake")
        
        // 2. 觸覺上的震動 (Taptic Feedback)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
    }
    
    /// 加入模糊背景
    /// - Parameters:
    ///   - style: 模糊樣式（預設為 .dark）
    ///   - alpha: 模糊透明度（0~1）
    func addBlurBackground(style: UIBlurEffect.Style = .dark, alpha: CGFloat = 1.0) {
        // 避免重複加入
        if let existingBlur = viewWithTag(Self.blurViewTag) {
            existingBlur.removeFromSuperview()
        }
        
        // 為了讓模糊效果明顯，必須把原本的背景色設為透明
        self.backgroundColor = .clear
        
        let blurEffect = UIBlurEffect(style: style)
        let blurView = UIVisualEffectView(effect: blurEffect)
        
        blurView.frame = bounds
        blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blurView.alpha = alpha
        blurView.tag = Self.blurViewTag
        
        // 確保插入在最底層
        insertSubview(blurView, at: 0)
    }
}


@IBDesignable
extension UIView {
    
    // MARK: - Border 邊框與圓角
    @IBInspectable var cornerRadius: CGFloat {
        get { return layer.cornerRadius }
        set {
            layer.cornerRadius = newValue
            layer.masksToBounds = newValue > 0 && shadowOpacity == 0
        }
    }
    
    @IBInspectable var borderWidth: CGFloat {
        get { return layer.borderWidth }
        set { layer.borderWidth = newValue }
    }
    
    @IBInspectable var borderColor: UIColor? {
        get {
            guard let cgColor = layer.borderColor else { return nil }
            return UIColor(cgColor: cgColor)
        }
        set { layer.borderColor = newValue?.cgColor }
    }
    
    // MARK: - Shadow 陰影
    @IBInspectable var shadowColor: UIColor? {
        get {
            guard let cgColor = layer.shadowColor else { return nil }
            return UIColor(cgColor: cgColor)
        }
        set { layer.shadowColor = newValue?.cgColor }
    }
    
    @IBInspectable var shadowOpacity: Float {
        get { return layer.shadowOpacity }
        set { layer.shadowOpacity = newValue }
    }
    
    @IBInspectable var shadowOffset: CGSize {
        get { return layer.shadowOffset }
        set { layer.shadowOffset = newValue }
    }
    
    @IBInspectable var shadowRadius: CGFloat {
        get { return layer.shadowRadius }
        set { layer.shadowRadius = newValue }
    }
}
