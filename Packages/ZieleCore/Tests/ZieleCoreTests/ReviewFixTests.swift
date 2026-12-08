import Foundation
import SwiftData
import Testing
@testable import ZieleCore

private let empty = ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: "")

@MainActor @Suite struct ReviewFixTests {
    // C1: rows created with Array(repeating:) share one id.
    @Test func startDayRepairsDuplicateIDs() throws {
        let store = makeStore()
        let shared = PlanItem(text: "")
        var todos = Array(repeating: shared, count: 3)
        todos[0].text = "Mail"; todos[1].text = "Wäsche"; todos[2].text = "Arzt"
        try store.startDay(day("2026-10-14"), main: item("Reel"), secondary: [], todos: todos)
        let plan = try #require(try store.plan(for: day("2026-10-14")))
        #expect(Set(plan.todos.map(\.id)).count == 3)
        try store.setDone(true, itemID: plan.todos[0].id, on: day("2026-10-14"))
        #expect(try store.plan(for: day("2026-10-14"))?.todos.map(\.done) == [true, false, false])
    }

    // I1: Sunday's reflection finished after midnight (Monday 00:02).
    @Test func yesterdayCanBeClosedAcrossWeekBoundary() throws {
        let store = makeStore(now: "2026-10-18T21:00")
        let mail = item("Mail")
        try store.startDay(day("2026-10-18"), main: item("Reel"), secondary: [], todos: [mail])
        let afterMidnight = makeStore(now: "2026-10-19T00:02", sharing: store)
        try afterMidnight.closeDay(day("2026-10-18"), ReflectionInput(good: "Gut", grateful: "", improve: "", noteForTomorrow: ""), carry: [mail.id])
        #expect(try afterMidnight.reflection(for: day("2026-10-18"))?.good == "Gut")
        #expect(try afterMidnight.plan(for: day("2026-10-19"))?.todos.map(\.id) == [mail.id])
        // Two days back is still locked.
        #expect(throws: PlanError.notEditable) {
            try afterMidnight.closeDay(day("2026-10-17"), empty, carry: [])
        }
    }

    // I3: re-opening a reflection preselects only what was carried before.
    @Test func carriedIDsReflectEarlierChoice() throws {
        let store = makeStore()
        let mail = item("Mail"), arzt = item("Arzt")
        try store.startDay(day("2026-10-14"), main: item("Reel"), secondary: [], todos: [mail, arzt])
        #expect(try store.carriedIDs(from: day("2026-10-14")) == nil) // never closed → caller defaults to all
        try store.closeDay(day("2026-10-14"), empty, carry: [mail.id])
        #expect(try store.carriedIDs(from: day("2026-10-14")) == [mail.id])
    }

    // M7: closing Monday on Wednesday carries into today, not into Tuesday.
    @Test func closingPastDayCarriesIntoToday() throws {
        let store = makeStore(now: "2026-10-14T20:00")
        let mail = item("Mail")
        try store.startDay(day("2026-10-12"), main: item("Mo"), secondary: [], todos: [mail])
        try store.closeDay(day("2026-10-12"), empty, carry: [mail.id])
        #expect(try store.plan(for: day("2026-10-13")) == nil)
        #expect(try store.plan(for: day("2026-10-14"))?.todos.map(\.id) == [mail.id])
    }
}

// M6: daily reminders cover 28 days (+ 4 weekly = 60 of iOS's 64 pending notifications).
@Test func defaultHorizonIsTwentyEightDays() {
    var settings = ReminderSettings()
    settings.weeklyEnabled = false
    let r = ReminderPlanner.reminders(now: date("2026-10-14T06:00"), settings: settings,
                                      startedDays: [], closedDays: [], calendar: berlin)
    #expect(r.count == 56)
    #expect(r.last?.id == "evening-2026-11-10")
}

@Test func springForwardMorningIsLocalTime() throws {
    let r = ReminderPlanner.reminders(now: date("2026-03-28T08:00"), settings: ReminderSettings(),
                                      startedDays: [], closedDays: [], calendar: berlin)
    let morning = try #require(r.first { $0.id == "morning-2026-03-29" })
    let c = berlin.dateComponents([.hour, .minute], from: morning.fireDate)
    #expect(c.hour == 7 && c.minute == 30)
}
