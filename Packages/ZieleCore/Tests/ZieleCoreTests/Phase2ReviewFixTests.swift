import Foundation
import Testing
@testable import ZieleCore

@MainActor @Suite struct Phase2ReviewFixTests {
    let store = makeCycleStore()   // today Wed 2026-10-14
    let today = day("2026-10-14")

    // I-1
    @Test func addPauseResumeRestoresLastRhythm() throws {
        let (_, goal, _) = try makeCycle(store, tactics: [])
        let gym = try store.addTactic(checkTactic("Gym", .perWeek(5)), to: goal)
        try store.pause(gym)
        #expect(!store.isActive(gym, on: today))
        try store.resume(gym)
        #expect(store.isActive(gym, on: today))
        #expect(store.period(of: gym, on: today)?.schedule == .perWeek(5))
    }

    // I-3
    @Test func plannedCycleTacticsAreEditableNotPaused() throws {
        let (_, _, tactics) = try makeCycle(store, start: "2026-10-19", tactics: [valueTactic("Protein", unit: "g", mode: .sum, target: 140)])
        let protein = tactics[0]
        #expect(store.isPlanned(protein))
        try store.updateTactic(protein, title: nil, schedule: nil, target: .some(160), valueMode: nil)
        #expect(protein.periods.count == 1)
        #expect(protein.periods[0].fromKey == "2026-10-19")
        #expect(protein.periods[0].target == 160)
        try store.resume(protein)
        #expect(protein.periods.count == 1)
    }

    // M-1 (re-graded)
    @Test func startOutsideRangeRejected() throws {
        let goal = GoalDraft(title: "A", metrics: [countMetric()], tactics: [])
        #expect(throws: CycleError.startOutOfRange) { try store.createCycle(draft(start: "2026-06-01", goals: [goal])) }
        #expect(throws: CycleError.startOutOfRange) { try store.createCycle(draft(start: "2027-11-01", goals: [goal])) }
        _ = try store.createCycle(draft(start: "2026-07-27", goals: [goal]))   // day 80 today: still active
    }
}

// I-2
private let cycle = CycleCalendar(start: day("2026-10-05"), calendar: berlin)

private func perWeekScore(_ periods: [TacticPeriod], done: [String], today: String) -> TacticScore {
    ScoreEngine.week(window: cycle.window(week: 2), today: day(today),
                     period: { d in periods.last { $0.covers(d) } },
                     isDone: { done.contains($0.rawValue) }, cycle: cycle)
}

@Test func raisingTimesPerWeekOnSundayKeepsTheWeek() {
    let periods = [TacticPeriod(fromKey: "2026-10-05", toKey: "2026-10-17", schedule: .perWeek(3)),
                   TacticPeriod(fromKey: "2026-10-18", schedule: .perWeek(6))]
    let s = perWeekScore(periods, done: ["2026-10-12", "2026-10-13", "2026-10-14"], today: "2026-10-20")
    #expect(s.planned == 3)
    #expect(s.percent == 100)
}

@Test func loweringTimesPerWeekOnSundayDoesNotInflate() {
    let periods = [TacticPeriod(fromKey: "2026-10-05", toKey: "2026-10-17", schedule: .perWeek(5)),
                   TacticPeriod(fromKey: "2026-10-18", schedule: .perWeek(3))]
    let s = perWeekScore(periods, done: ["2026-10-12", "2026-10-13", "2026-10-14", "2026-10-15"], today: "2026-10-20")
    #expect(s.planned == 5)
    #expect(s.percent == 80)
}
