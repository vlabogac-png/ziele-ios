import Foundation
import Testing
@testable import ZieleCore

/// Cycle from 5.10. (today 14.10. = day 10) with one goal: `metrics`, `tactics`, metric i linked to tactic i where given.
@MainActor
private func goalFixture(_ metrics: [Metric], _ tactics: [TacticDraft], links: [(Int, Int)] = [])
    throws -> (store: CycleStore, cycle: Cycle, goal: Goal, tactics: [Tactic]) {
    let store = makeCycleStore()
    let cycle = try store.createCycle(
        CycleDraft(start: day("2026-10-05"), vision: "V", threeYearVision: "",
                   goals: [GoalDraft(title: "Ziel", metrics: metrics, tactics: tactics)],
                   metricLinks: links.map { MetricLink(goal: 0, metric: $0.0, tactic: $0.1) }),
        trackingStart: day("2026-10-05"), enforceOnboardingLimits: false)
    let goal = try store.goals(of: cycle)[0]
    return (store, cycle, goal, try store.tactics(of: goal))
}

@MainActor @Test func countSource() throws {
    let f = try goalFixture([countMetric()], [checkTactic("1 Post")], links: [(0, 0)])
    for n in 5...13 { try f.store.writeLog(f.tactics[0], day: day(String(format: "2026-10-%02d", n)), done: true, value: nil) }
    let s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(s.current == 9)
    #expect(abs((s.expectedToday ?? 0) - 90.0 * 10 / 84) < 0.001)
    #expect(abs(s.progress - 0.1) < 0.001)
    #expect(!s.met)
}

@MainActor @Test func latestValueSource() throws {
    let weight = Metric(title: "Gewicht", unit: "kg", start: 73.5, target: 76, direction: .atLeast, source: .latestValue)
    let f = try goalFixture([weight], [valueTactic("Morgens wiegen", unit: "kg", mode: .replace, target: nil)], links: [(0, 0)])
    try f.store.writeLog(f.tactics[0], day: day("2026-10-12"), done: false, value: 74.7)
    try f.store.writeLog(f.tactics[0], day: day("2026-10-13"), done: false, value: 75.1)
    #expect(try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle).current == 75.1)
}

@MainActor @Test func atMostMet() throws {
    let waist = Metric(title: "Taille", unit: "cm", start: 84, target: 87, direction: .atMost, source: .latestValue)
    let f = try goalFixture([waist], [valueTactic("Taille messen", unit: "cm", mode: .replace, target: nil)], links: [(0, 0)])
    try f.store.writeLog(f.tactics[0], day: day("2026-10-13"), done: false, value: 85)
    var s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(s.met && s.progress == 1 && s.expectedToday == nil)
    try f.store.writeLog(f.tactics[0], day: day("2026-10-14"), done: false, value: 88)
    s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(!s.met)
    #expect(abs(s.progress - 87.0 / 88) < 0.001)
}

@MainActor @Test func goalAverageSource() throws {
    let avg = Metric(title: "Ø Erfüllung", unit: "%", start: 0, target: 80, direction: .atLeast, source: .goalAverage)
    let f = try goalFixture([avg], [checkTactic("A"), checkTactic("B")])
    // Week 1 (5.–11.): A done 4 of 7 days → cycle % for A over weeks 1–2 (2 past days of week 2, both done) = 6/9 = 67
    // B done all 7 + 2 → 100. Mean 83.5
    for n in 5...8 { try f.store.writeLog(f.tactics[0], day: day("2026-10-0\(n)"), done: true, value: nil) }
    for n in ["12", "13"] { try f.store.writeLog(f.tactics[0], day: day("2026-10-\(n)"), done: true, value: nil) }
    for n in ["05", "06", "07", "08", "09", "10", "11", "12", "13"] { try f.store.writeLog(f.tactics[1], day: day("2026-10-\(n)"), done: true, value: nil) }
    let s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(s.current == 83.5)
    #expect(s.met)
    #expect(s.expectedToday == nil)
}

@MainActor @Test func manualSource() throws {
    var m = Metric(title: "Follower", unit: "", start: 100, target: 200, direction: .atLeast, source: .manual)
    m.manualValue = 150
    let f = try goalFixture([m], [])
    let s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(s.current == 150)
    #expect(s.progress == 0.5)
}

@MainActor @Test func nilStartCountsFromFirstLog() throws {
    let pullups = Metric(title: "Klimmzüge", unit: "Wdh.", start: nil, target: 12, direction: .atLeast, source: .latestValue)
    let f = try goalFixture([pullups], [valueTactic("Klimmzüge", unit: "Wdh.", mode: .replace, target: nil, .perWeek(3))], links: [(0, 0)])
    var s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(s.current == nil && s.progress == 0 && !s.met)
    try f.store.writeLog(f.tactics[0], day: day("2026-10-12"), done: false, value: 7)
    try f.store.writeLog(f.tactics[0], day: day("2026-10-14"), done: false, value: 8)
    s = try f.store.status(of: f.goal.metrics[0], in: f.goal, cycle: f.cycle)
    #expect(s.current == 8)
    #expect(abs(s.progress - 1.0 / 5) < 0.001)
}

@Test func goalStatusLabels() {
    let met = MetricStatus(current: 1, progress: 1, met: true, expectedToday: nil)
    let ahead = MetricStatus(current: 12, progress: 0.13, met: false, expectedToday: 10.7)
    let behind = MetricStatus(current: 8, progress: 0.09, met: false, expectedToday: 10.7)
    #expect(MetricEngine.goalStatus([met, met]) == .reached)
    #expect(MetricEngine.goalStatus([met, behind, behind]) == .partly(met: 1, of: 3))
    #expect(MetricEngine.goalStatus([ahead]) == .onTrack)
    #expect(MetricEngine.goalStatus([behind]) == .behind)
    #expect(GoalStatus.reached.label == "erreicht")
    #expect(GoalStatus.partly(met: 1, of: 3).label == "1 von 3 erreicht")
    #expect(GoalStatus.onTrack.label == "auf Kurs")
    #expect(GoalStatus.behind.label == "hinter Plan")
}
