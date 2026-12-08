import Foundation
import Testing
@testable import ZieleCore

private let cycle = CycleCalendar(start: day("2026-10-05"), calendar: berlin)
private let week2 = cycle.window(week: 2)          // 12.–18.10.
private let afterWeek2 = day("2026-10-20")

private func score(_ schedule: Schedule, from: String = "2026-10-05", target: Double? = nil, done: Set<String>,
                   today: DayKey = afterWeek2, window: WeekWindow = week2) -> TacticScore {
    let period = TacticPeriod(fromKey: from, schedule: schedule, target: target)
    return ScoreEngine.week(window: window, today: today, period: { period.covers($0) ? period : nil },
                            isDone: { done.contains($0.rawValue) }, cycle: cycle)
}

@Test func dailyFullWeek() {
    let s = score(.daily, done: ["2026-10-12", "2026-10-13", "2026-10-14", "2026-10-15", "2026-10-16"])
    #expect(s.planned == 7 && s.done == 5)
    #expect(s.percent == 71)
}

@Test func perWeekProratedWhenAddedMidWeek() {
    #expect(score(.perWeek(5), from: "2026-10-14", done: ["2026-10-14", "2026-10-15", "2026-10-16", "2026-10-17"]).percent == 100)
    let three = score(.perWeek(5), from: "2026-10-14", done: ["2026-10-14", "2026-10-15", "2026-10-16"])
    #expect(three.planned == 4)
    #expect(three.percent == 75)
}

@Test func perWeekCapsDone() {
    let s = score(.perWeek(5), done: ["2026-10-12", "2026-10-13", "2026-10-14", "2026-10-15", "2026-10-16", "2026-10-17"])
    #expect(s.done == 5)
    #expect(s.percent == 100)
}

@Test func runningWeekDoesNotPunishToday() {
    let wed = day("2026-10-14")
    #expect(score(.daily, done: ["2026-10-12", "2026-10-13"], today: wed).percent == 100)
    #expect(score(.daily, done: ["2026-10-12", "2026-10-13", "2026-10-14"], today: wed).percent == 100)
    #expect(score(.daily, done: ["2026-10-12"], today: wed).percent == 50)
}

@Test func runningWeekPerWeek() {
    let s = score(.perWeek(5), done: ["2026-10-12"], today: day("2026-10-14"))
    #expect(abs(s.planned - 10.0 / 7.0) < 0.001)
    #expect(s.percent == 70)
}

@Test func onceTactic() {
    #expect(score(.once(week: 2), done: ["2026-10-13"]).percent == 100)
    #expect(score(.once(week: 2), done: []).percent == 0)
    #expect(score(.once(week: 2), done: [], today: day("2026-10-14")).percent == nil)
    #expect(score(.once(week: 3), done: []).percent == nil)
}

@Test func pastDaysUseTheirPeriodsTarget() {
    // The store stores `done` per day with the target valid that day; the engine only reads isDone.
    let old = TacticPeriod(fromKey: "2026-10-05", toKey: "2026-10-13", schedule: .daily, target: 140)
    let new = TacticPeriod(fromKey: "2026-10-14", schedule: .daily, target: 160)
    let s = ScoreEngine.week(window: week2, today: afterWeek2,
                             period: { d in [old, new].last { $0.covers(d) } },
                             isDone: { $0 == day("2026-10-13") }, cycle: cycle)
    #expect(s.planned == 7 && s.done == 1)
}

@Test func weeksBeforeTrackingStartAreNil() {
    let s = score(.daily, from: "2026-10-14", done: [], window: cycle.window(week: 1))
    #expect(s.percent == nil)
    #expect(s.planned == 0)
}

@Test func totalAndAverage() {
    let total = ScoreEngine.total([TacticScore(planned: 7, done: 5, percent: 71), TacticScore(planned: 4, done: 4, percent: 100)])
    #expect(total.percent == 82)
    #expect(ScoreEngine.cycleAverage(weekTotals: [88, 84, nil]) == 86)
    #expect(ScoreEngine.cycleAverage(weekTotals: [nil, nil]) == nil)
}

@Test func noScoreInWeek13() {
    let s = score(.daily, done: [], today: day("2027-01-05"), window: cycle.window(week: 13))
    #expect(s.percent == nil)
}

@MainActor @Test func storeWeekAndCycleScores() throws {
    let store = makeCycleStore(now: "2026-10-14T08:00")
    let (cycle, _, tactics) = try makeCycle(store, tactics: [checkTactic("A"), checkTactic("B")])
    for d in ["2026-10-12", "2026-10-13"] { try store.setDone(true, tactic: tactics[0], on: day(d)) }
    try store.setDone(true, tactic: tactics[1], on: day("2026-10-12"))
    let week = try store.weekScores(cycle: cycle, week: 1)
    #expect(week.perTactic[tactics[0].uid]?.percent == 100)
    #expect(week.perTactic[tactics[1].uid]?.percent == 50)
    #expect(week.total.percent == 75)
    let all = try store.cycleScores(cycle: cycle)
    #expect(all.weekTotals.count == 12)
    #expect(all.weekTotals[0] == 75)
    #expect(all.weekTotals[1] == nil)
    #expect(all.average == 75)
}
