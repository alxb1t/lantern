import AppKit
import SwiftUI

extension NSColor {
    /// A colour of the design. It follows the appearance, and *Increase contrast*, by itself.
    public static func token(_ token: ColourToken) -> NSColor {
        NSColor(name: nil) { appearance in
            let value = token.value(
                in: appearance.bestMatch(from: [
                    .aqua, .darkAqua, .accessibilityHighContrastAqua,
                    .accessibilityHighContrastDarkAqua,
                ]) ?? .darkAqua)
            func part(_ shift: UInt32) -> CGFloat { CGFloat((value >> shift) & 0xFF) / 255 }
            return NSColor(srgbRed: part(16), green: part(8), blue: part(0), alpha: 1)
        }
    }
}

extension ColourToken {
    /// The value in one of the four appearances of macOS.
    func value(in appearance: NSAppearance.Name) -> UInt32 {
        value(
            isDark: appearance == .darkAqua || appearance == .accessibilityHighContrastDarkAqua,
            isHighContrast: appearance == .accessibilityHighContrastAqua
                || appearance == .accessibilityHighContrastDarkAqua)
    }
}

extension Color {
    public init(_ token: ColourToken) { self.init(nsColor: .token(token)) }
}

extension LinearGradient {
    /// A ground, from its top to its bottom.
    init(_ token: GradientToken) {
        self.init(
            colors: [Color(token.top), Color(token.bottom)], startPoint: .top, endPoint: .bottom)
    }
}

extension Font {
    /// The type of the design, with figures of one width.
    public static func token(_ token: TypeToken) -> Font {
        .system(
            size: token.size, weight: token.weight.inSwiftUI,
            design: token.isMono ? .monospaced : .default
        ).monospacedDigit()
    }
}

extension TypeToken.Weight {
    fileprivate var inSwiftUI: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        }
    }
}
