import CoreGraphics
import ZieleCore

/// Space, radius and size tokens from design/tokens.json.
enum Metrics {
    static let screenX = value(Tokens.space, "screenX")
    static let screenTop = value(Tokens.space, "screenTop")
    static let sectionGap = value(Tokens.space, "sectionGap")
    static let cardPadding = value(Tokens.space, "cardPadding")
    static let rowPaddingY = value(Tokens.space, "rowPaddingY")

    static let radiusChip = value(Tokens.radius, "chip")
    static let radiusCheckbox = value(Tokens.radius, "checkbox")
    static let radiusCard = value(Tokens.radius, "card")
    static let radiusButton = value(Tokens.radius, "button")
    static let radiusPill = value(Tokens.radius, "pill")

    static let checkbox = value(Tokens.size, "checkbox")
    static let button = value(Tokens.size, "button")
    static let progressBar = value(Tokens.size, "progressBar")
    static let touchMin = value(Tokens.size, "touchMin")

    private static func value(_ table: [String: Double], _ key: String) -> CGFloat {
        CGFloat(table[key]!)
    }
}
