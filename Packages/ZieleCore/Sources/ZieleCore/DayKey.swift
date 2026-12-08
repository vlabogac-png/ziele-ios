import Foundation

/// A calendar day ("2026-10-14"), independent of time and time zone once created.
public struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let rawValue: String
    let year: Int
    let month: Int
    let day: Int

    public init?(_ raw: String) {
        let parts = raw.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        let components = DateComponents(year: y, month: m, day: d)
        guard let date = Self.utc.date(from: components),
              Self.utc.dateComponents([.year, .month, .day], from: date) == components else { return nil }
        self.init(year: y, month: m, day: d)
    }

    /// The day `date` falls on in `calendar`'s time zone.
    public init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    private init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
        rawValue = String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Midnight at the start of this day in `calendar`'s time zone.
    public func startDate(calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func adding(days: Int, calendar: Calendar) -> DayKey {
        let shifted = Self.utc.date(byAdding: .day, value: days, to: utcDate)!
        return DayKey(shifted, calendar: Self.utc)
    }

    /// Days from `self` to `other` (positive if `other` is later).
    public func distance(to other: DayKey) -> Int {
        Self.utc.dateComponents([.day], from: utcDate, to: other.utcDate).day!
    }

    // MARK: German formatting

    private static let weekdayNames = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"]

    /// "Mittwoch"
    public var weekdayLong: String { Self.weekdayNames[weekday - 1] }
    /// "Mi"
    public var weekdayShort: String { String(weekdayLong.prefix(2)) }
    /// "M"
    public var weekdayInitial: String { String(weekdayLong.prefix(1)) }
    /// "14.10."
    public var dayMonth: String { String(format: "%02d.%02d.", day, month) }
    /// "Mi, 14.10."
    public var shortWithWeekday: String { "\(weekdayShort), \(dayMonth)" }
    /// "14.10.2026"
    public var full: String { "\(dayMonth)\(year)" }

    /// 1 = Sunday … 7 = Saturday (Gregorian).
    var weekday: Int { Self.utc.component(.weekday, from: utcDate) }

    public var description: String { rawValue }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool { lhs.rawValue < rhs.rawValue }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let key = DayKey(raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid day \(raw)"))
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static func == (lhs: DayKey, rhs: DayKey) -> Bool { lhs.rawValue == rhs.rawValue }
    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }

    private var utcDate: Date { startDate(calendar: Self.utc) }

    /// Day arithmetic happens in UTC so DST never shifts a day.
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
}
