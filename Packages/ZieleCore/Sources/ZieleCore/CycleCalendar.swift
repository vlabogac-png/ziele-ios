import Foundation

public enum CycleState: Equatable, Sendable { case planned, active, week13, ended }

/// Where a day lies for the user: Startphase before week 1, weeks 1–12, Woche 13, after.
public enum CyclePhase: Equatable, Sendable { case startphase(daysUntilWeek1: Int), week(Int), week13, ended }

/// Start day of a cycle created today: weeks stay Monday–Sunday.
public enum CycleStart {
    /// Mon–Wed → Monday of this week (a shorter week 1); Thu–Sun → next Monday (Startphase until then).
    public static func start(for today: DayKey, calendar: Calendar) -> DayKey {
        let monday = CycleCalendar.monday(onOrBefore: today, calendar: calendar)
        return monday.distance(to: today) <= 2 ? monday : monday.adding(days: 7, calendar: calendar)
    }
}

/// Day and week arithmetic of one 12-week cycle (+ Woche 13).
/// Test builds may run shorter cycles (`weeks: 2`); the review week („Woche 13“) always follows.
public struct CycleCalendar: Equatable, Sendable {
    public static let defaultWeeks = 12
    public static let week13Days = 7

    public let start: DayKey
    let calendar: Calendar
    /// Weeks before the review week; 12 except in test builds.
    public let weeks: Int

    public init(start: DayKey, calendar: Calendar, weeks: Int = CycleCalendar.defaultWeeks) {
        self.start = start
        self.calendar = calendar
        self.weeks = weeks
    }

    /// 84 for a 12-week cycle.
    public var days: Int { weeks * 7 }

    /// Day 84, end of W12.
    public var lastDay: DayKey { start.adding(days: days - 1, calendar: calendar) }
    /// Day 91, end of Woche 13.
    public var week13End: DayKey { start.adding(days: days + Self.week13Days - 1, calendar: calendar) }

    /// 1-based; ≤ 0 before the start.
    public func dayIndex(_ day: DayKey) -> Int { start.distance(to: day) + 1 }

    /// 1…13, nil outside the cycle.
    public func week(of day: DayKey) -> Int? {
        let index = dayIndex(day)
        guard index >= 1, index <= days + Self.week13Days else { return nil }
        return (index - 1) / 7 + 1
    }

    public func state(on day: DayKey) -> CycleState {
        let index = dayIndex(day)
        if index < 1 { return .planned }
        if index <= days { return .active }
        if index <= days + Self.week13Days { return .week13 }
        return .ended
    }

    public func window(week: Int) -> WeekWindow {
        WeekWindow.containing(start.adding(days: (week - 1) * 7, calendar: calendar), anchor: start, calendar: calendar)
    }

    public static func monday(onOrBefore day: DayKey, calendar: Calendar) -> DayKey {
        WeekWindow.containing(day, anchor: nil, calendar: calendar).days[0]
    }

    public static func == (lhs: CycleCalendar, rhs: CycleCalendar) -> Bool { lhs.start == rhs.start }
}
