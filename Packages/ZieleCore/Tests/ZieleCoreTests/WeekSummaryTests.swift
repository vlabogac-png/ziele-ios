import Foundation
import Testing
@testable import ZieleCore

/// Cycle from Mon 14.9., today Mon 12.10. (week 5) → weeks 1–4 are complete.
@MainActor
private func habitsFixture(_ tactics: [(String, from: String)]) throws -> (DayStore, CycleStore, Cycle, Goal, [Tactic]) {
    let (days, cycles) = makeStores(now: "2026-10-12T08:00")
    let early = CycleStore(context: cycles.context, calendar: berlin, now: { date("2026-09-14T08:00") })
    let habits = Metric(title: "Ø Erfüllung", unit: "%", start: 0, target: 80, direction: .atLeast, source: .goalAverage)
    let cycle = try early.createCycle(
        CycleDraft(start: day("2026-09-14"), vision: "V", threeYearVision: "",
                   goals: [GoalDraft(title: "Gewohnheiten", metrics: [habits], tactics: tactics.map { checkTactic($0.0) })]),
        trackingStart: day("2026-09-14"), enforceOnboardingLimits: false)
    let goal = try cycles.goals(of: cycle)[0]
    let created = try cycles.tactics(of: goal)
    for (t, spec) in zip(created, tactics) { t.periods[0].fromKey = spec.from }
    return (days, cycles, cycle, goal, created)
}

@MainActor
private func tick(_ cycles: CycleStore, _ t: Tactic, from: String, days count: Int, skipping skip: Set<Int> = []) throws {
    for i in 0..<count where !skip.contains(i) {
        try cycles.writeLog(t, day: day(from).adding(days: i, calendar: berlin), done: true, value: nil)
    }
}

@MainActor @Test func habitHintNeedsFourWeeksEach() throws {
    let (_, cycles, cycle, _, ts) = try habitsFixture([("Meditation", from: "2026-09-14"), ("Lesen", from: "2026-09-28")])
    try tick(cycles, ts[0], from: "2026-09-14", days: 28)
    try tick(cycles, ts[1], from: "2026-09-28", days: 14)
    #expect(try WeekReview.newHabitHint(cycle: cycle, week: 4, cycles: cycles) == nil)
}

@MainActor @Test func habitHintWhenAllHabitsStable() throws {
    let (_, cycles, cycle, goal, ts) = try habitsFixture([("Meditation", from: "2026-09-14"), ("Kalte Dusche", from: "2026-09-14")])
    try tick(cycles, ts[0], from: "2026-09-14", days: 28, skipping: [3, 10, 17, 24])   // 6/7 = 86 % each week
    try tick(cycles, ts[1], from: "2026-09-14", days: 28)
    #expect(try WeekReview.newHabitHint(cycle: cycle, week: 4, cycles: cycles)?.uid == goal.uid)
    // One weak week breaks it.
    let weak = try habitsFixture([("Meditation", from: "2026-09-14")])
    try tick(weak.1, weak.4[0], from: "2026-09-14", days: 28, skipping: [7, 8, 9])  // week 2: 4/7
    #expect(try WeekReview.newHabitHint(cycle: weak.2, week: 4, cycles: weak.1) == nil)
}

@MainActor @Test func reduceHintAfterTwoWeakWeeks() throws {
    let (_, cycles, cycle, _, ts) = try habitsFixture([("Post", from: "2026-09-14")])
    try tick(cycles, ts[0], from: "2026-09-28", days: 4)          // week 3: 4/7 = 57 %
    try tick(cycles, ts[0], from: "2026-10-05", days: 3)          // week 4: 3/7 = 43 %
    #expect(try WeekReview.reduceHint(cycle: cycle, week: 4, cycles: cycles))
    try tick(cycles, ts[0], from: "2026-10-05", days: 7)          // week 4: 100 %
    #expect(try !WeekReview.reduceHint(cycle: cycle, week: 4, cycles: cycles))
}

@MainActor @Test func summaryCountsDaysAndMains() throws {
    let (days, cycles, cycle, _, ts) = try habitsFixture([("Post", from: "2026-09-14")])
    try tick(cycles, ts[0], from: "2026-10-05", days: 7)
    for (raw, done) in [("2026-10-05", true), ("2026-10-06", false), ("2026-10-08", true)] {
        let plan = DayPlan(dateKey: raw)
        plan.main = PlanItem(text: "H", done: done)
        plan.startedAt = date("\(raw)T07:00")
        days.context.insert(plan)
    }
    let s = try WeekReview.summary(cycle: cycle, week: 4, days: days, cycles: cycles)
    #expect(s.daysPlanned == 3)
    #expect(s.mainsDone == 2 && s.mainsPlanned == 3)
    #expect(s.score == 100 && s.won)
    #expect(s.perTactic.map(\.title) == ["Post"])
}

@MainActor @Test func wonAt85() throws {
    let (days, cycles) = makeStores()
    let cycle = try DeveloperSeed.applyZyklus1(cycles: cycles)
    let s = try WeekReview.summary(cycle: cycle, week: 1, days: days, cycles: cycles)
    #expect(s.score == 85)
    #expect(s.won)
}
