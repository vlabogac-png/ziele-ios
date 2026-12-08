import Foundation
import SwiftData
import Testing
@testable import ZieleCore

/// Test builds can shorten cycles to 2 weeks so the cycle end can be lived through quickly.

@Test func defaultCycleStaysTwelveWeeks() {
    let cal = CycleCalendar(start: day("2026-10-12"), calendar: berlin)
    #expect(cal.weeks == 12)
    #expect(cal.days == 84)
    #expect(cal.lastDay == day("2027-01-03"))
}

@Test func twoWeekCycleEndsAfterTwoWeeks() {
    let cal = CycleCalendar(start: day("2026-10-12"), calendar: berlin, weeks: 2)
    #expect(cal.days == 14)
    #expect(cal.lastDay == day("2026-10-25"))
    #expect(cal.state(on: day("2026-10-25")) == .active)
    #expect(cal.state(on: day("2026-10-26")) == .week13)
    #expect(cal.week(of: day("2026-10-26")) == 3)
    #expect(cal.state(on: day("2026-11-01")) == .week13)
    #expect(cal.state(on: day("2026-11-02")) == .ended)
}

@MainActor private func twoWeekStore(now: String) -> CycleStore {
    let base = makeStores(now: now)
    let fixed = date(now)
    return CycleStore(context: base.days.context, calendar: berlin, now: { fixed }, cycleWeeks: 2)
}

@MainActor @Test func storeRunsTwoWeekCycle() throws {
    let store = twoWeekStore(now: "2026-10-27T08:00")   // Tuesday of the review week
    let (cycle, _, _) = try makeCycle(store, tactics: [checkTactic("A")])
    #expect(store.phase(of: cycle, on: store.today) == .week13)
    #expect(store.nextCycleStart(after: cycle) == day("2026-11-02"))
    #expect(try store.cycleScores(cycle: cycle).weekTotals.count == 2)
    #expect(try store.agenda(cycle).planWeek == nil, "no week 3 to plan")
}

@MainActor @Test func twoWeekCycleReviewsLastWeekOnItsSunday() throws {
    let store = twoWeekStore(now: "2026-10-25T08:00")   // Sunday, end of week 2
    let (cycle, _, _) = try makeCycle(store, tactics: [checkTactic("A")])
    let agenda = try store.agenda(cycle)
    #expect(agenda.reviewWeek == 2)
    #expect(agenda.planWeek == nil)
}

@Test func expectedMetricValueFollowsCycleLength() {
    let metric = Metric(title: "Posts", unit: "", start: 0, target: 14, direction: .atLeast, source: .count)
    #expect(MetricEngine.expected(metric, start: 0, dayIndex: 7, days: 14) == 7)
    #expect(MetricEngine.expected(metric, start: 0, dayIndex: 42, days: 84) == 7)
}

@MainActor @Test func shareCardKnowsCycleLength() throws {
    let store = twoWeekStore(now: "2026-10-14T08:00")
    let (cycle, _, _) = try makeCycle(store, tactics: [checkTactic("A")])
    let card = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "")
    #expect(card.cycleDays == 14)
}
