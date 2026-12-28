import AppKit
import SwiftUI

extension NSColor {
    /// A colour of the design. It follows the appearance, and *Increase contrast*, by itself.
    public static func token(_ token: ColourToken) -> NSColor {
        NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua,
                .accessibilityHighContrastDarkAqua,
            ])
            let value = token.value(
                isDark: match == .darkAqua || match == .accessibilityHighContrastDarkAqua,
                isHighContrast: match == .accessibilityHighContrastAqua
                    || match == .accessibilityHighContrastDarkAqua)
            func part(_ shift: UInt32) -> CGFloat { CGFloat((value >> shift) & 0xFF) / 255 }
            return NSColor(srgbRed: part(16), green: part(8), blue: part(0), alpha: 1)
        }
    }
}

extension Color {
    public init(_ token: ColourToken) { self.init(nsColor: .token(token)) }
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
