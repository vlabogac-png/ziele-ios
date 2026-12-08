// Values mirror design/tokens.json. TokensTests fails when the two drift apart.

public struct ColorTokens: Equatable, Sendable {
    public let bg: String
    public let text: String
    public let textSecondary: String
    public let textMuted: String
    public let placeholder: String
    public let surface: String
    public let border: String
    public let borderStrong: String
    public let chipBorder: String
    public let track: String
    public let fill: String
    public let onFill: String
}

public struct TypeToken: Equatable, Sendable {
    public let size: Double
    public let weight: Int
    public let letterSpacing: Double
    public let lineHeight: Double?
    public let mono: Bool
    public let uppercase: Bool

    init(size: Double, weight: Int, letterSpacing: Double = 0, lineHeight: Double? = nil,
         mono: Bool = false, uppercase: Bool = false) {
        self.size = size
        self.weight = weight
        self.letterSpacing = letterSpacing
        self.lineHeight = lineHeight
        self.mono = mono
        self.uppercase = uppercase
    }
}

public enum Tokens {
    public static let light = ColorTokens(
        bg: "#FFFFFF", text: "#111111", textSecondary: "#3A3A38", textMuted: "#6B6B68",
        placeholder: "#767672", surface: "#F5F5F3", border: "#E6E6E3", borderStrong: "#111111",
        chipBorder: "#D6D6D2", track: "#DEDEDA", fill: "#111111", onFill: "#FFFFFF")

    public static let dark = ColorTokens(
        bg: "#0E0E0E", text: "#F2F2F0", textSecondary: "#C4C4C0", textMuted: "#9A9A96",
        placeholder: "#8E8E8A", surface: "#1A1A1A", border: "#262626", borderStrong: "#F2F2F0",
        chipBorder: "#3A3A38", track: "#2E2E2E", fill: "#F2F2F0", onFill: "#0E0E0E")

    public static let type: [String: TypeToken] = [
        "h1": TypeToken(size: 34, weight: 800, letterSpacing: -1, lineHeight: 1.05),
        "display": TypeToken(size: 48, weight: 800, letterSpacing: -2),
        "goal": TypeToken(size: 18, weight: 700),
        "body": TypeToken(size: 15, weight: 500),
        "bodyLarge": TypeToken(size: 16, weight: 400, lineHeight: 1.45),
        "breadcrumb": TypeToken(size: 13, weight: 400),
        "label": TypeToken(size: 11, weight: 400, letterSpacing: 0.88, mono: true, uppercase: true),
        "number": TypeToken(size: 12, weight: 400, mono: true),
        "stat": TypeToken(size: 20, weight: 500, mono: true),
        "tab": TypeToken(size: 11, weight: 500),
    ]

    public static let space: [String: Double] = [
        "screenX": 24, "screenTop": 56, "sectionGap": 26, "cardPadding": 16, "rowPaddingY": 12,
    ]

    public static let radius: [String: Double] = [
        "chip": 4, "checkbox": 5, "card": 10, "button": 12, "pill": 16,
    ]

    public static let size: [String: Double] = [
        "checkbox": 22, "button": 54, "tabBar": 84, "progressBar": 3, "touchMin": 44,
    ]
}
