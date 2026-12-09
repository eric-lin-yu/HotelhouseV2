//
//  CALayer+Extension.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/30.
//
import UIKit

extension CALayer {
    
    func applyShadow(color: UIColor,
                     alpha: Float = 1.0,
                     x: CGFloat,
                     y: CGFloat,
                     blur: CGFloat,
                     spread: CGFloat = 0) {
        masksToBounds = false
        
        shadowColor = color.cgColor
        shadowOpacity = alpha
        shadowOffset = CGSize(width: x, height: y)
        shadowRadius = blur
        
        if spread == 0 {
            shadowPath = nil
        } else {
            let rect = bounds.insetBy(dx: -spread, dy: -spread)
            shadowPath = UIBezierPath(rect: rect).cgPath
        }
        
    }
}

@IBDesignable extension CALayer {
    @IBInspectable var borderColorIB: UIColor? {
        get {
            return borderColor != nil ? UIColor(cgColor: borderColor!) : nil
        }
        set {
            borderColor = newValue?.cgColor
        }
    }
}
