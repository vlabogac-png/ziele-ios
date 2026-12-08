import Foundation
import SwiftData
import UserNotifications
import ZieleCore

/// Keys for the reminder settings in UserDefaults (shared with SettingsView's @AppStorage).
enum ReminderKeys {
    static let morningEnabled = "reminder.morningEnabled"
    static let morningMinutes = "reminder.morningMinutes"
    static let eveningEnabled = "reminder.eveningEnabled"
    static let eveningMinutes = "reminder.eveningMinutes"
    static let weeklyEnabled = "reminder.weeklyEnabled"
    static let weeklyWeekday = "reminder.weeklyWeekday"
    static let weeklyMinutes = "reminder.weeklyMinutes"
    /// The „Damit du dranbleibst“ sheet was answered (or the setup predates it).
    static let sheetAnswered = "reminder.sheetAnswered"
    static let settings = [morningEnabled, morningMinutes, eveningEnabled, eveningMinutes,
                           weeklyEnabled, weeklyWeekday, weeklyMinutes]
}

extension ReminderSettings {
    /// Current settings from UserDefaults, falling back to the defaults (07:30 / 21:00, both on).
    static var stored: ReminderSettings {
        let defaults = UserDefaults.standard
        var settings = ReminderSettings()
        if defaults.object(forKey: ReminderKeys.morningEnabled) != nil {
            settings.morningEnabled = defaults.bool(forKey: ReminderKeys.morningEnabled)
        }
        if defaults.object(forKey: ReminderKeys.morningMinutes) != nil {
            settings.morningMinutes = defaults.integer(forKey: ReminderKeys.morningMinutes)
        }
        if defaults.object(forKey: ReminderKeys.eveningEnabled) != nil {
            settings.eveningEnabled = defaults.bool(forKey: ReminderKeys.eveningEnabled)
        }
        if defaults.object(forKey: ReminderKeys.eveningMinutes) != nil {
            settings.eveningMinutes = defaults.integer(forKey: ReminderKeys.eveningMinutes)
        }
        if defaults.object(forKey: ReminderKeys.weeklyEnabled) != nil {
            settings.weeklyEnabled = defaults.bool(forKey: ReminderKeys.weeklyEnabled)
        }
        if defaults.object(forKey: ReminderKeys.weeklyWeekday) != nil {
            settings.weeklyWeekday = defaults.integer(forKey: ReminderKeys.weeklyWeekday)
        }
        if defaults.object(forKey: ReminderKeys.weeklyMinutes) != nil {
            settings.weeklyMinutes = defaults.integer(forKey: ReminderKeys.weeklyMinutes)
        }
        return settings
    }

    /// Any reminder setting was ever saved, i.e. reminders were set up before the sheet existed.
    static var hasStored: Bool {
        ReminderKeys.settings.contains { UserDefaults.standard.object(forKey: $0) != nil }
    }

    func store() {
        let defaults = UserDefaults.standard
        defaults.set(morningEnabled, forKey: ReminderKeys.morningEnabled)
        defaults.set(morningMinutes, forKey: ReminderKeys.morningMinutes)
        defaults.set(eveningEnabled, forKey: ReminderKeys.eveningEnabled)
        defaults.set(eveningMinutes, forKey: ReminderKeys.eveningMinutes)
        defaults.set(weeklyEnabled, forKey: ReminderKeys.weeklyEnabled)
        defaults.set(weeklyWeekday, forKey: ReminderKeys.weeklyWeekday)
        defaults.set(weeklyMinutes, forKey: ReminderKeys.weeklyMinutes)
    }
}

/// Replaces our pending local notifications with what ReminderPlanner says should be scheduled.
@MainActor
final class ReminderScheduler {
    private var center: UNUserNotificationCenter { .current() }
    private var running: Task<Void, Never>?

    func requestAuthorizationIfNeeded() async {
        guard await authorizationStatus() == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Whether to show the reminder sheet now (after onboarding).
    func shouldAskAfterOnboarding() async -> Bool {
        let answered = await isAnswered()
        return ReminderOnboarding.shouldAsk(answered: answered, hasStoredSettings: ReminderSettings.hasStored,
                                            permissionDetermined: await authorizationStatus() != .notDetermined)
    }

    /// The sheet's answer: store the times with everything on or off, then ask iOS (only when turning on) and sync.
    func answerSheet(enable: Bool, times: ReminderSettings, store: DayStore) async {
        var settings = times
        settings.morningEnabled = enable
        settings.eveningEnabled = enable
        settings.weeklyEnabled = enable
        settings.store()
        UserDefaults.standard.set(true, forKey: ReminderKeys.sheetAnswered)
        if enable { await requestAuthorizationIfNeeded() }
        await sync(store: store)
    }

    /// Answered, or set up before the sheet existed (stored settings or a decided permission):
    /// such setups are marked answered so their reminders stay as they were (spec §8, §10.6).
    private func isAnswered() async -> Bool {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: ReminderKeys.sheetAnswered) { return true }
        let permissionDetermined = await authorizationStatus() != .notDetermined
        guard ReminderSettings.hasStored || permissionDetermined else { return false }
        defaults.set(true, forKey: ReminderKeys.sheetAnswered)
        return true
    }

    /// Runs one sync at a time; overlapping runs could re-add a reminder that was just turned off.
    func sync(store: DayStore) async {
        let previous = running
        let task = Task { @MainActor in
            await previous?.value
            await self.performSync(store: store)
        }
        running = task
        await task.value
    }

    private func performSync(store: DayStore) async {
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { id in ReminderPlanner.idPrefixes.contains { id.hasPrefix($0) } }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        guard let state = try? store.reminderState(from: store.today, days: ReminderPlanner.defaultDaysAhead) else { return }
        let settings = ReminderOnboarding.effectiveSettings(.stored, answered: await isAnswered(),
                                                            hasStoredSettings: ReminderSettings.hasStored)
        let reminders = ReminderPlanner.reminders(now: store.currentDate, settings: settings,
                                                  startedDays: state.started, closedDays: state.closed,
                                                  calendar: store.calendar,
                                                  plannedWeekStarts: plannedWeekStarts(store))
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let components = store.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
        }
        #if DEBUG
        NSLog("[Reminders] scheduled %@", " \(reminders.count): \(reminders.prefix(4).map(\.id).joined(separator: ", ")) …")
        #endif
    }

    /// Mondays of weeks the user has already planned (their Wochenplanung reminder is skipped).
    private func plannedWeekStarts(_ store: DayStore) -> Set<DayKey> {
        guard let cycles = try? store.context.fetch(FetchDescriptor<Cycle>()),
              let plans = try? store.context.fetch(FetchDescriptor<WeekPlan>()) else { return [] }
        let starts = Dictionary(cycles.map { ($0.uid, $0.startKey) }, uniquingKeysWith: { a, _ in a })
        return Set(plans.filter { $0.startedAt != nil }.compactMap { plan in
            starts[plan.cycleUID].flatMap(DayKey.init)?.adding(days: (plan.week - 1) * 7, calendar: store.calendar)
        })
    }
}
