import Foundation
import Testing
@testable import ZieleCore

@MainActor @Suite struct StartphaseTests {
    @Test func startRule() {
        #expect(CycleStart.start(for: day("2026-10-14"), calendar: berlin) == day("2026-10-12"))
        #expect(CycleStart.start(for: day("2026-10-15"), calendar: berlin) == day("2026-10-19"))
        #expect(CycleStart.start(for: day("2026-10-18"), calendar: berlin) == day("2026-10-19"))
        #expect(CycleStart.start(for: day("2026-10-19"), calendar: berlin) == day("2026-10-19"))
    }

    @Test func startphaseTacticsDueToday() throws {
        let store = makeCycleStore(now: "2026-10-15T08:00")
        let (cycle, _, tactics) = try makeCycle(store, start: "2026-10-19", tracking: "2026-10-15", tactics: [checkTactic("Gym")])
        #expect(try store.tacticsDue(on: day("2026-10-15"), cycle: cycle).map(\.uid) == [tactics[0].uid])
        #expect(store.phase(of: cycle, on: day("2026-10-15")) == .startphase(daysUntilWeek1: 4))
        #expect(store.phase(of: cycle, on: day("2026-10-19")) == .week(1))
        #expect(store.phase(of: cycle, on: day("2026-10-14")) == nil)
        #expect(store.trackingStart(of: cycle) == day("2026-10-15"))
    }

    @Test func startphaseCountsForMetricsNotScores() throws {
        let early = makeCycleStore(now: "2026-10-15T08:00")
        let cycle = try early.createCycle(draft(start: "2026-10-19", goals: [GoalDraft(title: "Posts", metrics: [countMetric()], tactics: [checkTactic("1 Post")])],
                                                links: [MetricLink(goal: 0, metric: 0, tactic: 0)]),
                                          trackingStart: day("2026-10-15"))
        let goal = try early.goals(of: cycle)[0]
        let tactic = try early.tactics(of: goal)[0]
        try early.setDone(true, tactic: tactic, on: day("2026-10-15"))
        let nextDay = CycleStore(context: early.context, calendar: berlin, now: { date("2026-10-16T08:00") })
        try nextDay.setDone(true, tactic: tactic, on: day("2026-10-16"))
        let later = CycleStore(context: early.context, calendar: berlin, now: { date("2026-10-20T08:00") })
        #expect(try later.status(of: goal.metrics[0], in: goal, cycle: cycle).current == 2)
        let week1 = try later.weekScores(cycle: cycle, week: 1).total
        #expect(week1.done == 0)
        #expect(try later.cycleScores(cycle: cycle).weekTotals[0] == 0)
    }

    @Test func activeCycleIsPlannedSuccessorWithTracking() throws {
        let seed = makeCycleStore()
        let first = try DeveloperSeed.applyZyklus1(cycles: seed)
        let week13 = CycleStore(context: seed.context, calendar: berlin, now: { date("2026-12-30T10:00") })
        _ = try week13.createCycle(draft(start: week13.nextCycleStart(after: first).rawValue,
                                         goals: [GoalDraft(title: "Neu", metrics: [countMetric()], tactics: [checkTactic("T")])]),
                                   trackingStart: day("2026-12-30"))
        #expect(try week13.activeCycle()?.number == 2)
        #expect(try week13.startedCycle()?.number == 1)
    }

    @Test func activeCycleWithoutSuccessorIsStarted() throws {
        let store = makeCycleStore()
        _ = try makeCycle(store, tactics: [checkTactic("T")])
        #expect(try store.activeCycle()?.number == 1)
    }

    @Test func fiveTacticsAllowedSixRejected() throws {
        let five = draft(goals: [GoalDraft(title: "Z", metrics: [countMetric()], tactics: (1...5).map { checkTactic("T\($0)") })])
        try five.validate(enforceOnboardingLimits: true)
        let six = draft(goals: [GoalDraft(title: "Z", metrics: [countMetric()], tactics: (1...6).map { checkTactic("T\($0)") })])
        #expect(throws: CycleError.tooManyTactics) { try six.validate(enforceOnboardingLimits: true) }
    }
}
