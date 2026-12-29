import SwiftUI
import UIKit

struct ColorToken: Equatable {
    let light: UInt32
    let dark: UInt32

    var uiColor: UIColor {
        UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        }
    }

    var color: Color {
        Color(uiColor)
    }

    func resolved(for style: UIUserInterfaceStyle) -> UIColor {
        uiColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

enum Palette {
    static let background = ColorToken(light: 0xF4F7FA, dark: 0x0A1219)
    static let surface = ColorToken(light: 0xFFFFFF, dark: 0x101C26)
    static let textPrimary = ColorToken(light: 0x0A1E2E, dark: 0xF4F7FA)
    static let textSecondary = ColorToken(light: 0x4E6B80, dark: 0x9DB4C6)
    static let accent = ColorToken(light: 0x2F5D8A, dark: 0x6F9AC8)
    static let brandAccent = ColorToken(light: 0x46739E, dark: 0x8FB4D8)
    static let accentSoft = ColorToken(light: 0xE2ECF5, dark: 0x14273A)
    static let mint = ColorToken(light: 0x3E8FA3, dark: 0x6FBED3)
    static let coral = ColorToken(light: 0xA85A4E, dark: 0xD98A7C)
    static let onAccent = ColorToken(light: 0xFFFFFF, dark: 0xFFFFFF)
    static let onSignal = ColorToken(light: 0x0F172A, dark: 0x0F172A)
    static let divider = ColorToken(light: 0xCFDCE8, dark: 0x24394A)
}
