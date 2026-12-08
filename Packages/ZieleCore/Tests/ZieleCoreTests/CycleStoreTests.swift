import Foundation
import SwiftData
import Testing
@testable import ZieleCore

@MainActor @Suite struct CycleStoreTests {
    let store = makeCycleStore()

    @Test func createCycleWithGoalsAndLinks() throws {
        let cycle = try store.createCycle(draft(
            goals: [GoalDraft(title: "90 Posts", metrics: [countMetric()], tactics: [checkTactic("1 Post")])],
            links: [MetricLink(goal: 0, metric: 0, tactic: 0)]))
        #expect(cycle.number == 1)
        #expect(cycle.startKey == "2026-10-12")
        let goals = try store.goals(of: cycle)
        #expect(goals.map(\.title) == ["90 Posts"])
        let tactic = try #require(try store.tactics(of: goals[0]).first)
        #expect(goals[0].metrics[0].tacticUID == tactic.uid)
        #expect(tactic.periods.first?.fromKey == "2026-10-14")
    }

    @Test func startMustBeMonday() throws {
        #expect(throws: CycleError.notMonday) {
            try store.createCycle(draft(start: "2026-10-14", goals: [GoalDraft(title: "A", metrics: [countMetric()], tactics: [])]))
        }
    }

    @Test func onboardingLimits() throws {
        let goal = { (n: Int) in GoalDraft(title: "Ziel \(n)", metrics: [countMetric()], tactics: [checkTactic("T")]) }
        #expect(throws: CycleError.tooManyGoals) {
            try store.createCycle(draft(goals: (1...4).map(goal)))
        }
        #expect(throws: CycleError.tooManyMetrics) {
            try store.createCycle(draft(goals: [GoalDraft(title: "A", metrics: (1...4).map { countMetric("M\($0)") }, tactics: [])]))
        }
        let many = GoalDraft(title: "A", metrics: [countMetric()], tactics: (1...6).map { checkTactic("T\($0)") })
        #expect(throws: CycleError.tooManyTactics) { try store.createCycle(draft(goals: [many])) }
        #expect(throws: CycleError.tooManyGoals) {
            try store.createCycle(draft(goals: (1...4).map(goal)), enforceOnboardingLimits: false)
        }
        let six = GoalDraft(title: "A", metrics: [countMetric()], tactics: (1...6).map { checkTactic("T\($0)") })
        _ = try store.createCycle(draft(goals: [six]), enforceOnboardingLimits: false)
    }

    @Test func blankTitlesRejected() throws {
        #expect(throws: CycleError.emptyTitle) {
            try store.createCycle(draft(goals: [GoalDraft(title: "  ", metrics: [countMetric()], tactics: [])]))
        }
        let flat = Metric(title: "Gewicht", unit: "kg", start: 76, target: 76, direction: .atLeast, source: .manual)
        #expect(throws: CycleError.invalidMetric) {
            try store.createCycle(draft(goals: [GoalDraft(title: "Körper", metrics: [flat], tactics: [])]))
        }
    }

    @Test func nextCycleNumberIncrements() throws {
        let june = CycleStore(context: store.context, calendar: berlin, now: { date("2026-06-03T08:00") })
        let first = try june.createCycle(draft(start: "2026-06-01", goals: [GoalDraft(title: "Alt", metrics: [countMetric()], tactics: [])]))
        #expect(try store.needsOnboarding())
        let second = try store.createCycle(draft(goals: [GoalDraft(title: "Neu", metrics: [countMetric()], tactics: [])]))
        #expect(second.number == 2)
        #expect(try store.currentCycle()?.uid == second.uid)
        #expect(try store.context.fetchCount(FetchDescriptor<Cycle>()) == 2)
        #expect(first.number == 1)
        #expect(try !store.needsOnboarding())
    }

    @Test func needsOnboardingWithoutCycle() throws {
        #expect(try store.needsOnboarding())
    }

    @Test func deleteGoalOnlyWithoutEntries() throws {
        let cycle = try store.createCycle(draft(goals: [
            GoalDraft(title: "A", metrics: [countMetric()], tactics: [checkTactic("T")]),
            GoalDraft(title: "B", metrics: [countMetric()], tactics: [checkTactic("U")]),
        ]))
        let goals = try store.goals(of: cycle)
        let tactic = try #require(try store.tactics(of: goals[0]).first)
        let log = TacticLog()
        log.tacticUID = tactic.uid
        log.dateKey = "2026-10-14"
        log.done = true
        store.context.insert(log)
        #expect(throws: CycleError.hasEntries) { try store.deleteGoal(goals[0]) }
        try store.deleteGoal(goals[1])
        #expect(try store.goals(of: cycle).map(\.title) == ["A"])
    }

    @Test func addGoalRespectsLimit() throws {
        let cycle = try store.createCycle(draft(goals: (1...3).map { GoalDraft(title: "Z\($0)", metrics: [countMetric()], tactics: []) }))
        #expect(throws: CycleError.tooManyGoals) { try store.addGoal(title: "Z4", metrics: [countMetric()], to: cycle) }
    }

    @Test func trackingStartAppliesToPeriods() throws {
        let cycle = try store.createCycle(draft(start: "2026-10-05",
            goals: [GoalDraft(title: "A", metrics: [countMetric()], tactics: [checkTactic("T")])]),
            trackingStart: day("2026-10-05"))
        let tactic = try #require(try store.tactics(of: try store.goals(of: cycle)[0]).first)
        #expect(tactic.periods.first?.fromKey == "2026-10-05")
    }
}

/// Bug report 15.10.: saving a new goal in the editor failed with "Bitte einen Titel eingeben"
/// because the editor's untouched, empty Kennzahl row was validated.
@MainActor @Test func blankMetricRowsAreIgnored() throws {
    let store = makeCycleStore()
    let cycle = try store.createCycle(draft(goals: [GoalDraft(title: "A", metrics: [countMetric()], tactics: [])]))
    let blank = Metric(title: "  ", unit: "", start: 0, target: 1, direction: .atLeast, source: .manual)
    let goal = try store.addGoal(title: "Lesen", metrics: [blank], to: cycle)
    #expect(goal.metrics.isEmpty)
    try store.updateGoal(goal, title: "Lesen", metrics: [countMetric("Bücher", target: 12), blank])
    #expect(goal.metrics.map(\.title) == ["Bücher"])
}
