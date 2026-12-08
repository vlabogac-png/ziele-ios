import SwiftUI
import UIKit
import ZieleCore

extension Color {
    static let zBg = token(\.bg)
    static let zText = token(\.text)
    static let zTextSecondary = token(\.textSecondary)
    static let zTextMuted = token(\.textMuted)
    static let zPlaceholder = token(\.placeholder)
    static let zSurface = token(\.surface)
    static let zBorder = token(\.border)
    static let zBorderStrong = token(\.borderStrong)
    static let zChipBorder = token(\.chipBorder)
    static let zTrack = token(\.track)
    static let zFill = token(\.fill)
    static let zOnFill = token(\.onFill)

    /// Dynamic color that follows the system light/dark setting.
    private static func token(_ key: KeyPath<ColorTokens, String>) -> Color {
        let light = UIColor(hex: Tokens.light[keyPath: key])
        let dark = UIColor(hex: Tokens.dark[keyPath: key])
        return Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

private extension UIColor {
    convenience init(hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255,
                  green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255,
                  alpha: 1)
    }
}
