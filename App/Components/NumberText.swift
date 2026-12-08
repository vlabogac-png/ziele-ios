import Foundation

enum NumberText {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 1
        f.usesGroupingSeparator = false
        return f
    }()

    /// "74,2", "140", "2900"
    static func string(_ value: Double) -> String {
        formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// Parses "74,2" or "74.2".
    static func parse(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }

    /// "96 / 140 g", "74,2 kg", "– cm"
    static func value(_ value: Double?, target: Double?, unit: String) -> String {
        let current = value.map(string) ?? "–"
        let suffix = unit.isEmpty ? "" : " \(unit)"
        if let target { return "\(current) / \(string(target))\(suffix)" }
        return "\(current)\(suffix)"
    }
}
