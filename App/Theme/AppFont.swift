import SwiftUI
import ZieleCore

/// Text styles from design/tokens.json → `type`, scaled with Dynamic Type.
enum ZStyle: String {
    case h1, display, goal, body, bodyLarge, breadcrumb, label, number, stat, tab

    var token: TypeToken { Tokens.type[rawValue]! }

    var font: Font {
        .custom(fontName, size: token.size, relativeTo: textStyle)
    }

    private var fontName: String {
        let family = token.mono ? "JetBrainsMono" : "Inter"
        switch token.weight {
        case 800: return "\(family)-ExtraBold"
        case 700: return "\(family)-Bold"
        case 500: return "\(family)-Medium"
        default: return "\(family)-Regular"
        }
    }

    private var textStyle: Font.TextStyle {
        switch self {
        case .h1, .display: .largeTitle
        case .goal, .stat: .title3
        case .body, .bodyLarge: .body
        case .breadcrumb: .subheadline
        case .label, .number, .tab: .caption
        }
    }
}

private struct ZTextModifier: ViewModifier {
    let style: ZStyle

    func body(content: Content) -> some View {
        let token = style.token
        content
            .font(style.font)
            .tracking(token.letterSpacing)
            .textCase(token.uppercase ? .uppercase : nil)
            .lineSpacing(token.lineHeight.map { ($0 - 1) * token.size } ?? 0)
    }
}

extension View {
    func zText(_ style: ZStyle) -> some View {
        modifier(ZTextModifier(style: style))
    }
}
