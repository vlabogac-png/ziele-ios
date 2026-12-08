import Foundation

/// The seven days of one week. Without an anchor weeks run Monday–Sunday;
/// with an anchor (cycle start) they run from the anchor's weekday on.
public struct WeekWindow: Equatable, Sendable {
    public let days: [DayKey]

    public static func containing(_ day: DayKey, anchor: DayKey?, calendar: Calendar) -> WeekWindow {
        let offset: Int
        if let anchor {
            offset = ((anchor.distance(to: day) % 7) + 7) % 7
        } else {
            offset = (day.weekday + 5) % 7 // Monday → 0 … Sunday → 6
        }
        let start = day.adding(days: -offset, calendar: calendar)
        return WeekWindow(days: (0..<7).map { start.adding(days: $0, calendar: calendar) })
    }

    public func contains(_ day: DayKey) -> Bool {
        days.first! <= day && day <= days.last!
    }

    /// "12.–18.10." or "28.09.–04.10."
    public var label: String {
        let first = days.first!, last = days.last!
        if first.month == last.month {
            return String(format: "%02d.–", first.day) + last.dayMonth
        }
        return "\(first.dayMonth)–\(last.dayMonth)"
    }
}
