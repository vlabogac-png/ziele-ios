import Foundation

public struct ReminderSettings: Codable, Equatable, Sendable {
    public var morningEnabled = true
    /// Minutes after midnight; 07:30
    public var morningMinutes = 7 * 60 + 30
    public var eveningEnabled = true
    /// Minutes after midnight; 21:00
    public var eveningMinutes = 21 * 60
    public var weeklyEnabled = true
    /// Calendar weekday, 1 = Sonntag
    public var weeklyWeekday = 1
    /// Minutes after midnight; 18:00
    public var weeklyMinutes = 18 * 60

    public init() {}
}

public struct Reminder: Equatable, Sendable {
    public let id: String
    public let fireDate: Date
    public let title: String
    public let body: String
}

/// Which reminders to schedule: one per enabled kind and day, skipping steps already done
/// and times already past.
public enum ReminderPlanner {
    public static let idPrefixes = ["morning-", "evening-", "weekly-"]
    /// 28 days × 2 + 4 weekly = 60 of the 64 notifications iOS keeps pending, so reminders
    /// keep coming for four weeks even if the app isn't opened.
    public static let defaultDaysAhead = 28
    public static let weeklyCount = 4

    public static func reminders(now: Date, settings: ReminderSettings, startedDays: Set<DayKey>,
                                 closedDays: Set<DayKey>, calendar: Calendar, daysAhead: Int = defaultDaysAhead,
                                 plannedWeekStarts: Set<DayKey> = []) -> [Reminder] {
        let today = DayKey(now, calendar: calendar)
        var result: [Reminder] = []
        for offset in 0..<daysAhead {
            let day = today.adding(days: offset, calendar: calendar)
            if settings.morningEnabled, !startedDays.contains(day) {
                result.append(Reminder(id: "morning-\(day.rawValue)",
                                       fireDate: fireDate(day, settings.morningMinutes, calendar),
                                       title: "Tag planen",
                                       body: "Ein Hauptziel, zwei Ziele, ein paar To-dos."))
            }
            if settings.eveningEnabled, !closedDays.contains(day) {
                result.append(Reminder(id: "evening-\(day.rawValue)",
                                       fireDate: fireDate(day, settings.eveningMinutes, calendar),
                                       title: "Abendreflexion",
                                       body: "Wie war dein Tag? Zwei Minuten zum Abschließen."))
            }
        }
        if settings.weeklyEnabled {
            result += weekly(now: now, today: today, settings: settings, plannedWeekStarts: plannedWeekStarts, calendar: calendar)
        }
        return result.filter { $0.fireDate > now }.sorted { $0.fireDate < $1.fireDate }
    }

    /// "Wochenplanung" on the next 4 chosen weekdays; an occurrence is left out when the
    /// week starting the next day is already planned.
    private static func weekly(now: Date, today: DayKey, settings: ReminderSettings,
                               plannedWeekStarts: Set<DayKey>, calendar: Calendar) -> [Reminder] {
        var result: [Reminder] = []
        var occurrences = 0
        var day = today
        while occurrences < weeklyCount {
            let fire = fireDate(day, settings.weeklyMinutes, calendar)
            if day.weekday == settings.weeklyWeekday, fire > now {
                occurrences += 1
                if !plannedWeekStarts.contains(day.adding(days: 1, calendar: calendar)) {
                    result.append(Reminder(id: "weekly-\(day.rawValue)", fireDate: fire, title: "Wochenplanung",
                                           body: "Rückblick und drei Hauptziele für die nächste Woche."))
                }
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return result
    }

    private static func fireDate(_ day: DayKey, _ minutes: Int, _ calendar: Calendar) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: day.startDate(calendar: calendar))
        components.hour = minutes / 60
        components.minute = minutes % 60
        return calendar.date(from: components)!
    }
}

/// First-run rules for the „Damit du dranbleibst“ sheet after onboarding (spec 2026-10-16 §5, §10.6).
public enum ReminderOnboarding {
    /// Show the sheet: not answered, no reminder keys stored, permission not yet determined.
    public static func shouldAsk(answered: Bool, hasStoredSettings: Bool, permissionDetermined: Bool) -> Bool {
        !answered && !hasStoredSettings && !permissionDetermined
    }

    /// Settings while the sheet is unanswered on a new install: everything off, times kept.
    public static func effectiveSettings(_ stored: ReminderSettings, answered: Bool, hasStoredSettings: Bool) -> ReminderSettings {
        guard !answered, !hasStoredSettings else { return stored }
        var off = stored
        off.morningEnabled = false
        off.eveningEnabled = false
        off.weeklyEnabled = false
        return off
    }
}
