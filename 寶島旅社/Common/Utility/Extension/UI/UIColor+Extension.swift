//
//  UIColor+Extension.swift
//  寶島旅社
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/25.
//

import UIKit

extension UIColor {
        
    // MARK: - Chat Room Theme
    
    /// 聊天室主題色階層，用來依據使用者選擇的主色產生不同亮度背景與對應文字色。
    public enum ColorTheme: Int {
        case Theme_1
        case Theme_2
        case Theme_3
        case Theme_4
        case Theme_5
    }
    
    /// 解析六碼 RGB 或八碼 RGBA；六碼使用 alpha 參數，格式不符時回傳透明色。
    class func hexColor(_ string: String, alpha: CGFloat = 1.0) -> UIColor {
        var cString:String = string.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if (cString.hasPrefix("#")) {
            cString.remove(at: cString.startIndex)
        }

        if ((cString.count) != 6 && (cString.count) != 8) {
            return UIColor.clear
        }

        var rgbValue:UInt64 = 0
        Scanner(string: cString).scanHexInt64(&rgbValue)

        if (cString.count) == 8 {
            return UIColor(red: CGFloat((rgbValue & 0xFF000000) >> 24) / 255.0,
                           green: CGFloat((rgbValue & 0x00FF0000) >> 16) / 255.0,
                           blue: CGFloat((rgbValue & 0x0000FF00) >> 8) / 255.0,
                           alpha: CGFloat(rgbValue & 0x000000FF) / 255.0
            )
        }else{
            return UIColor(red: CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0,
                           green: CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0,
                           blue: CGFloat(rgbValue & 0x0000FF) / 255.0,
                           alpha: alpha
            )
        }
        
    }
    
    public func changeBGColor(hexColorStr: String, colorTheme: ColorTheme) -> UIColor {
        if hexColorStr == "" {
            return self
        }
        let newColor = UIColor.hexColor(hexColorStr)
        
        var h: CGFloat = 0, s: CGFloat = 0, l: CGFloat = 0, a: CGFloat = 0
        if newColor.getHue(&h, saturation: &s, lightness: &l, alpha: &a) {
            
            switch colorTheme {
            case .Theme_2:
                l = l + (0.9 - l) * (1/4)
            case .Theme_3:
                l = l + (0.9 - l) * (2/4)
            case .Theme_4:
                l = l + (0.9 - l) * (3/4)
            case .Theme_5:
                l = 0.9
            default:
                break
            }
            
            return UIColor.init(hue: h, saturation: s, lightness: l, alpha: a)
        }else{
            return self
        }
    }
    
    public func changeTintColor(hexColorStr: String, colorTheme: ColorTheme) -> UIColor {
        if hexColorStr == "" {
            return self
        }
        let newColor = UIColor.hexColor(hexColorStr)
        
        var h: CGFloat = 0, s: CGFloat = 0, l: CGFloat = 0, a: CGFloat = 0
        if newColor.getHue(&h, saturation: &s, lightness: &l, alpha: &a) {
            
            switch colorTheme {
            case .Theme_2:
                l = l + (0.9 - l) * (1/4)
            case .Theme_3:
                l = l + (0.9 - l) * (2/4)
            case .Theme_4:
                l = l + (0.9 - l) * (3/4)
            case .Theme_5:
                l = 0.9
            default:
                break
            }
            
            if l >= 0.5 {
                return .gray3E3E3E
            } else {
                return .grayF5F5F5
            }
        }else{
            return self
        }
    }
    
    public func getColorLightness(hexColorStr: String, colorTheme: ColorTheme) -> Float {
        if hexColorStr == "" {
            return 1.0
        }
        let newColor = UIColor.hexColor(hexColorStr)
        
        var h: CGFloat = 0, s: CGFloat = 0, l: CGFloat = 0, a: CGFloat = 0
        if newColor.getHue(&h, saturation: &s, lightness: &l, alpha: &a) {
            
            switch colorTheme {
            case .Theme_2:
                l = l + (0.9 - l) * (1/4)
            case .Theme_3:
                l = l + (0.9 - l) * (2/4)
            case .Theme_4:
                l = l + (0.9 - l) * (3/4)
            case .Theme_5:
                l = 0.9
            default:
                break
            }
            return Float(l)
        }else{
            return 1.0
        }
    }
    
    convenience init(hue: CGFloat, saturation: CGFloat, lightness: CGFloat, alpha: CGFloat) {
        precondition(0...1 ~= hue &&
                     0...1 ~= saturation &&
                     0...1 ~= lightness &&
                     0...1 ~= alpha, "input range is out of range 0...1")
        
        //From HSL TO HSB ---------
        var newSaturation: CGFloat = 0.0
        
        let brightness = lightness + saturation * min(lightness, 1-lightness)
        
        if brightness == 0 { newSaturation = 0.0 }
        else {
            newSaturation = 2 * (1 - lightness / brightness)
        }
        //---------
        
        self.init(hue: hue, saturation: newSaturation, brightness: brightness, alpha: alpha)
    }
    
    public func getHue(_ hue: UnsafeMutablePointer<CGFloat>?, saturation: UnsafeMutablePointer<CGFloat>?, lightness: UnsafeMutablePointer<CGFloat>?, alpha: UnsafeMutablePointer<CGFloat>?) -> Bool {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if !(self.getHue(&h, saturation: &s, brightness: &b, alpha: &a)){
            return false
        }
        
        let  l :CGFloat = b - b * s / 2
        let  m :CGFloat = min(l, 1 - l)
            s = (m != 0 ? ((b - l) / m) : 0)
        
        if ((hue) != nil) {
            hue?.pointee = h
        }
        
        if ((saturation) != nil) {
            saturation?.pointee = s
        }
        
        if ((lightness) != nil) {
            lightness?.pointee = l
        }
        
        if ((alpha) != nil) {
            alpha?.pointee = a
        }
        
        return true
    }
    
    func alpha(_ a: CGFloat) -> UIColor {
        self.withAlphaComponent(a)
    }
    
    func overlaid(with overlay: UIColor) -> UIColor {
        var bgR: CGFloat = 0, bgG: CGFloat = 0, bgB: CGFloat = 0, bgA: CGFloat = 0
        var fgR: CGFloat = 0, fgG: CGFloat = 0, fgB: CGFloat = 0, fgA: CGFloat = 0
        
        // 取得底色與頂層顏色的 RGBA
        self.getRed(&bgR, green: &bgG, blue: &bgB, alpha: &bgA)
        overlay.getRed(&fgR, green: &fgG, blue: &fgB, alpha: &fgA)
        
        // 計算混合後的顏色分量
        let r = fgR * fgA + bgR * (1 - fgA)
        let g = fgG * fgA + bgG * (1 - fgA)
        let b = fgB * fgA + bgB * (1 - fgA)
        let a = max(bgA, fgA) // 通常取較大者或特定公式計算
        
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
}

// MARK: - iOS Color Library
extension UIColor {
    
    // MARK: - Black
    /// #000000
    static let black000000 = UIColor.hexColor("000000")
    /// #0000001A, opacity 5%
    static let black000000Alpha5 = UIColor.hexColor("000000", alpha: 0.05)
    /// #0000001A, opacity 12%
    static let black000000Alpha12 = UIColor.hexColor("000000", alpha: 0.12)
    /// #00000040, opacity 20%
    static let black000000Alpha20 = UIColor.hexColor("000000", alpha: 0.20)
    
    // MARK: - Gray
    /// #3E3E3E
    static let gray3E3E3E = UIColor.hexColor("3E3E3E")
    /// #8B8B8B
    static let gray8B8B8B = UIColor.hexColor("8B8B8B")
    /// #AEAEAE
    static let grayAEAEAE = UIColor.hexColor("AEAEAE")
    /// #EBEBEB
    static let grayEBEBEB = UIColor.hexColor("EBEBEB")
    /// #EFEFEF
    static let grayEFEFEF = UIColor.hexColor("EFEFEF")
    /// #F5F5F5
    static let grayF5F5F5 = UIColor.hexColor("F5F5F5")
    
    // MARK: - White
    /// #FFFFFF
    static let whiteFFFFFF = UIColor.hexColor("FFFFFF")
    /// #FFFFFF, opacity 80%
    static let whiteFFFFFFAlpha80 = UIColor.hexColor("FFFFFF", alpha: 0.8)
    
    // MARK: - Blue
    /// #2988F7
    static let blue2988F7 = UIColor.hexColor("2988F7")
    
    // MARK: - Red
    /// #DF3636
    static let redDF3636 = UIColor.hexColor("DF3636")
    /// #DF3636, opacity 5%
    static let redDF3636Alpha05 = UIColor.hexColor("DF3636", alpha: 0.05)
    
    // MARK: - Orange
    /// #F9935C
    static let orangeF9935C = UIColor.hexColor("F9935C")

    // MARK: - Green
    /// #18C740
    static let green18C740 = UIColor.hexColor("18C740")
    
    // MARK: - Yellow
    /// #FFB400
    static let yellowFFB400 = UIColor.hexColor("FFB400")
    /// #FFE198
    static let yellowFFE198 = UIColor.hexColor("FFE198")
    /// #FFF1CF
    static let yellowFFF1CF = UIColor.hexColor("FFF1CF")
    /// #FFFAED
    static let yellowFFFAED = UIColor.hexColor("FFFAED")
}

// MARK: - SafeSay Background
extension UIColor {
    
    /// #F6F6F6 overlaid with #FFF9EA at 20%
    static let saWhiteBackground = UIColor.grayF5F5F5.overlaid(with: UIColor.yellowFFFAED.alpha(0.2))
}

// MARK: - 寶島旅社配色與既有 Hex API
extension UIColor {
    /// 草綠色（主色調），#B6C9BB。
    static let sageGreen = UIColor.hexColor("B6C9BB")
    /// 淡翡翠綠，#68A983。
    static let fadedJadeGreen = UIColor.hexColor("68A983")
    /// 白煙色，與共用灰階使用相同色值。
    static let whitesmokeGray = UIColor.grayF5F5F5
    /// 橙紅色（文字色調），#F74311。
    static let orangeRed = UIColor.hexColor("F74311")
    /// 薄霧玫瑰色，#F9C6CF。
    static let mistyRose = UIColor.hexColor("F9C6CF")

    /// 保留既有 RGB（三碼／六碼）與 ARGB（八碼）格式；不同於 hexColor 的八碼 RGBA。
    convenience init(hexString: String) {
        let hex = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int = UInt64()
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
}
