import Foundation
import SwiftData
import Testing
@testable import ZieleCore

@MainActor @Suite struct TacticStoreTests {
    let store = makeCycleStore()   // today Wed 2026-10-14
    let today = day("2026-10-14")

    @Test func sumModeAddsAndSetTotalReplaces() throws {
        let protein = try makeCycle(store, tactics: [valueTactic("Protein", unit: "g", mode: .sum, target: 140)]).tactics[0]
        for _ in 1...3 { try store.enterValue(30, tactic: protein, on: today) }
        #expect(try store.log(protein, on: today)?.value == 90)
        #expect(try !store.isDone(protein, on: today))
        try store.enterValue(60, tactic: protein, on: today)
        #expect(try store.log(protein, on: today)?.value == 150)
        #expect(try store.isDone(protein, on: today))
        try store.setValueTotal(100, tactic: protein, on: today)
        #expect(try store.log(protein, on: today)?.value == 100)
        #expect(try !store.isDone(protein, on: today))
        try store.setValueTotal(nil, tactic: protein, on: today)
        #expect(try store.log(protein, on: today) == nil)
    }

    @Test func replaceModeKeepsLast() throws {
        let weight = try makeCycle(store, tactics: [valueTactic("Gewicht", unit: "kg", mode: .replace, target: nil)]).tactics[0]
        try store.enterValue(75.0, tactic: weight, on: today)
        try store.enterValue(74.8, tactic: weight, on: today)
        #expect(try store.log(weight, on: today)?.value == 74.8)
        #expect(try store.isDone(weight, on: today))
    }

    @Test func editAppliesFromTodayOnly() throws {
        let protein = try makeCycle(store, tactics: [valueTactic("Protein", unit: "g", mode: .sum, target: 140)]).tactics[0]
        try store.updateTactic(protein, title: nil, schedule: nil, target: .some(160), valueMode: nil)
        #expect(protein.periods.count == 2)
        #expect(protein.periods[0] == TacticPeriod(fromKey: "2026-10-12", toKey: "2026-10-13", schedule: .daily, target: 140))
        #expect(protein.periods[1] == TacticPeriod(fromKey: "2026-10-14", schedule: .daily, target: 160))
        #expect(store.period(of: protein, on: day("2026-10-13"))?.target == 140)
        // A second change today edits today's period in place.
        try store.updateTactic(protein, title: "Eiweiß", schedule: .perWeek(5), target: nil, valueMode: nil)
        #expect(protein.periods.count == 2)
        #expect(protein.periods[1].schedule == .perWeek(5))
        #expect(protein.periods[1].target == 160)
        #expect(protein.title == "Eiweiß")
    }

    @Test func pauseOnCreationDayLeavesNoActiveDay() throws {
        let (_, goal, _) = try makeCycle(store, tactics: [])
        let tactic = try store.addTactic(checkTactic("Lesen"), to: goal)
        #expect(tactic.periods.first?.fromKey == "2026-10-14")
        try store.pause(tactic)
        #expect(!store.isActive(tactic, on: today))
        #expect(!tactic.periods.contains { $0.covers(today) })
    }

    @Test func resumeSameDayDoesNotDuplicate() throws {
        let tactic = try makeCycle(store, tactics: [checkTactic("Meditation")]).tactics[0]
        try store.pause(tactic)
        #expect(tactic.periods.map(\.toKey) == ["2026-10-13"])
        try store.resume(tactic)
        try store.resume(tactic)
        #expect(tactic.periods.count == 2)
        #expect(tactic.periods[1].fromKey == "2026-10-14")
        #expect(store.isActive(tactic, on: today))
    }

    @Test func endIsFinal() throws {
        let tactic = try makeCycle(store, tactics: [checkTactic("Meditation")]).tactics[0]
        try store.end(tactic)
        #expect(tactic.endedKey == "2026-10-14")
        #expect(!store.isActive(tactic, on: today))
        #expect(throws: CycleError.notEditable) { try store.resume(tactic) }
    }

    @Test func nothingDueInWeek13() throws {
        let late = makeCycleStore(now: "2026-12-29T08:00")
        let (cycle, _, _) = try makeCycle(late, start: "2026-10-05", tactics: [checkTactic("Post")])
        #expect(try late.tacticsDue(on: day("2026-12-29"), cycle: cycle).isEmpty)
    }

    @Test func perWeekShownUntilQuotaMet() throws {
        let saturday = makeCycleStore(now: "2026-10-17T08:00")
        let (cycle, _, tactics) = try makeCycle(saturday, tactics: [checkTactic("Gym", .perWeek(5))])
        let gym = tactics[0]
        for d in ["2026-10-12", "2026-10-13", "2026-10-14", "2026-10-15"] { try saturday.setDone(true, tactic: gym, on: day(d)) }
        #expect(try saturday.tacticsDue(on: day("2026-10-17"), cycle: cycle).map(\.title) == ["Gym"])
        try saturday.setDone(true, tactic: gym, on: day("2026-10-16"))
        #expect(try saturday.tacticsDue(on: day("2026-10-17"), cycle: cycle).isEmpty)
        try saturday.setDone(false, tactic: gym, on: day("2026-10-16"))
        try saturday.setDone(true, tactic: gym, on: day("2026-10-17"))
        #expect(try saturday.tacticsDue(on: day("2026-10-17"), cycle: cycle).map(\.title) == ["Gym"])
    }

    @Test func onceDueOnlyInItsWeek() throws {
        let (cycle, _, tactics) = try makeCycle(store, start: "2026-10-05", tactics: [checkTactic("Anmelden", .once(week: 2))])
        #expect(try store.tacticsDue(on: today, cycle: cycle).map(\.title) == ["Anmelden"])
        let nextWeek = CycleStore(context: store.context, calendar: berlin, now: { date("2026-10-19T08:00") })
        #expect(try nextWeek.tacticsDue(on: day("2026-10-19"), cycle: cycle).isEmpty)
        try store.setDone(true, tactic: tactics[0], on: day("2026-10-13"))
        #expect(try store.tacticsDue(on: today, cycle: cycle).isEmpty)
    }

    @Test func logsOutsideEditableWindowThrow() throws {
        let tactic = try makeCycle(store, start: "2026-10-05", tactics: [checkTactic("Post")]).tactics[0]
        #expect(throws: CycleError.notEditable) { try store.setDone(true, tactic: tactic, on: day("2026-10-11")) }
        #expect(throws: CycleError.notEditable) { try store.enterValue(1, tactic: tactic, on: day("2026-10-15")) }
    }

    @Test func softLimitWarning() throws {
        let (cycle, goal, _) = try makeCycle(store, tactics: (1...3).map { checkTactic("T\($0)") })
        #expect(try store.softLimitWarning(adding: goal))
        let other = try store.addGoal(title: "Zwei", metrics: [countMetric()], to: cycle)
        #expect(try !store.softLimitWarning(adding: other))
        for n in 1...3 { _ = try store.addTactic(checkTactic("U\(n)"), to: other) }
        let third = try store.addGoal(title: "Drei", metrics: [countMetric()], to: cycle)
        _ = try store.addTactic(checkTactic("V1"), to: third)
        #expect(try !store.softLimitWarning(adding: third))   // 7 active
        _ = try store.addTactic(checkTactic("V2"), to: third)
        #expect(try store.softLimitWarning(adding: third))    // 8 active
    }

    @Test func deleteOnlyWithoutLogs() throws {
        let (_, _, tactics) = try makeCycle(store, tactics: [checkTactic("A"), checkTactic("B")])
        try store.setDone(true, tactic: tactics[0], on: today)
        #expect(throws: CycleError.hasEntries) { try store.delete(tactics[0]) }
        try store.delete(tactics[1])
        // Unticking removes the log, so a mistaken tick doesn't block deleting.
        try store.setDone(false, tactic: tactics[0], on: today)
        try store.delete(tactics[0])
        #expect(try store.context.fetchCount(FetchDescriptor<Tactic>()) == 0)
    }
}
