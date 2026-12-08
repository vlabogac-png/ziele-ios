import Foundation
import Testing
@testable import ZieleCore

/// Daily reminders only (the weekly one has its own tests below).
private var dailyOnly: ReminderSettings {
    var s = ReminderSettings()
    s.weeklyEnabled = false
    return s
}

private func plan(at now: String, settings: ReminderSettings = dailyOnly,
                  started: Set<DayKey> = [], closed: Set<DayKey> = []) -> [Reminder] {
    ReminderPlanner.reminders(now: date(now), settings: settings, startedDays: started,
                              closedDays: closed, calendar: berlin, daysAhead: 7)
}

@Test func defaultsGiveFourteen() {
    let r = plan(at: "2026-10-14T06:00")
    #expect(r.count == 14)
    #expect(r.first?.id == "morning-2026-10-14")
    #expect(r.first?.fireDate == date("2026-10-14T07:30"))
    #expect(r.first?.title == "Tag planen")
    #expect(r.first?.body == "Ein Hauptziel, zwei Ziele, ein paar To-dos.")
    #expect(r[1].id == "evening-2026-10-14")
    #expect(r[1].fireDate == date("2026-10-14T21:00"))
    #expect(r[1].title == "Abendreflexion")
    #expect(r[1].body == "Wie war dein Tag? Zwei Minuten zum Abschließen.")
    #expect(r.last?.id == "evening-2026-10-20")
    #expect(r.map(\.fireDate) == r.map(\.fireDate).sorted())
}

@Test func skipsStartedDay() {
    let ids = plan(at: "2026-10-14T06:00", started: [day("2026-10-14")]).map(\.id)
    #expect(!ids.contains("morning-2026-10-14"))
    #expect(ids.contains("evening-2026-10-14"))
}

@Test func skipsClosedDay() {
    let ids = plan(at: "2026-10-14T06:00", closed: [day("2026-10-14")]).map(\.id)
    #expect(!ids.contains("evening-2026-10-14"))
    #expect(ids.contains("morning-2026-10-14"))
}

@Test func skipsPastTimes() {
    let r = plan(at: "2026-10-14T22:00")
    #expect(!r.contains { $0.id.hasSuffix("2026-10-14") })
    #expect(r.first?.id == "morning-2026-10-15")
}

@Test func disabledKindsOmitted() {
    var settings = dailyOnly
    settings.morningEnabled = false
    let r = plan(at: "2026-10-14T06:00", settings: settings)
    #expect(r.count == 7)
    #expect(r.allSatisfy { $0.id.hasPrefix("evening-") })
}

@Test func customTime() {
    var settings = dailyOnly
    settings.morningMinutes = 6 * 60 + 5
    #expect(plan(at: "2026-10-14T06:00", settings: settings).first?.fireDate == date("2026-10-14T06:05"))
}

@Test func dstMorningIsLocalTime() throws {
    let r = plan(at: "2026-10-24T08:00")
    let morning = try #require(r.first { $0.id == "morning-2026-10-25" })
    let c = berlin.dateComponents([.hour, .minute], from: morning.fireDate)
    #expect(c.hour == 7)
    #expect(c.minute == 30)
}

@MainActor @Test func reminderStateFromStore() throws {
    let store = makeStore()
    try store.startDay(day("2026-10-14"), main: item("Reel"), secondary: [], todos: [item("Mail")])
    try store.closeDay(day("2026-10-14"), ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: ""), carry: [])
    _ = try store.draft(for: day("2026-10-15")) // unstarted draft doesn't count
    let state = try store.reminderState(from: day("2026-10-14"), days: 7)
    #expect(state.started == [day("2026-10-14")])
    #expect(state.closed == [day("2026-10-14")])
}

@Test func weeklyOnSundays() {
    let r = ReminderPlanner.reminders(now: date("2026-10-14T06:00"), settings: ReminderSettings(),
                                      startedDays: [], closedDays: [], calendar: berlin)
        .filter { $0.id.hasPrefix("weekly-") }
    #expect(r.map(\.id) == ["weekly-2026-10-18", "weekly-2026-10-25", "weekly-2026-11-01", "weekly-2026-11-08"])
    #expect(r.first?.fireDate == date("2026-10-18T18:00"))
    #expect(r.first?.title == "Wochenplanung")
    #expect(r.first?.body == "Rückblick und drei Hauptziele für die nächste Woche.")
}

@Test func weeklySkippedWhenPlanned() {
    let r = ReminderPlanner.reminders(now: date("2026-10-14T06:00"), settings: ReminderSettings(),
                                      startedDays: [], closedDays: [], calendar: berlin,
                                      plannedWeekStarts: [day("2026-10-19")])
    #expect(!r.contains { $0.id == "weekly-2026-10-18" })
    #expect(r.contains { $0.id == "weekly-2026-10-25" })
}

@Test func totalStaysUnder64() {
    let r = ReminderPlanner.reminders(now: date("2026-10-14T06:00"), settings: ReminderSettings(),
                                      startedDays: [], closedDays: [], calendar: berlin)
    #expect(r.count == 60)
    #expect(r.count <= 64)
}

// MARK: Reminder sheet after onboarding (spec 2026-10-16 §5, §10.6)

@Test func newInstallAsks() {
    #expect(ReminderOnboarding.shouldAsk(answered: false, hasStoredSettings: false, permissionDetermined: false))
}

@Test func existingUserSkipsSheet() {
    #expect(!ReminderOnboarding.shouldAsk(answered: false, hasStoredSettings: true, permissionDetermined: false))
    #expect(!ReminderOnboarding.shouldAsk(answered: false, hasStoredSettings: false, permissionDetermined: true))
}

@Test func answeredNeverAsks() {
    #expect(!ReminderOnboarding.shouldAsk(answered: true, hasStoredSettings: false, permissionDetermined: false))
}

@Test func newInstallRemindersOffUntilAnswered() {
    let s = ReminderOnboarding.effectiveSettings(ReminderSettings(), answered: false, hasStoredSettings: false)
    #expect(!s.morningEnabled && !s.eveningEnabled && !s.weeklyEnabled)
    #expect(s.morningMinutes == ReminderSettings().morningMinutes)
    let answered = ReminderOnboarding.effectiveSettings(ReminderSettings(), answered: true, hasStoredSettings: false)
    #expect(answered == ReminderSettings())
}

@Test func existingSettingsUnchanged() {
    var stored = ReminderSettings()
    stored.eveningEnabled = false
    stored.morningMinutes = 6 * 60
    #expect(ReminderOnboarding.effectiveSettings(stored, answered: false, hasStoredSettings: true) == stored)
}
