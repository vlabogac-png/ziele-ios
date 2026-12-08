import Foundation
import SwiftData
import Testing
@testable import ZieleCore

@MainActor
private func cycleStore(_ now: String) throws -> (CycleStore, Cycle) {
    let store = makeCycleStore(now: now)
    let june = CycleStore(context: store.context, calendar: berlin, now: { date("2026-10-05T08:00") })
    let cycle = try june.createCycle(draft(start: "2026-10-05", goals: [GoalDraft(title: "A", metrics: [countMetric()], tactics: [])]))
    return (store, cycle)
}

@MainActor @Test func agendaSundayAndMonday() throws {
    let (sunday, cycle) = try cycleStore("2026-10-18T18:00")
    #expect(try sunday.agenda(cycle) == WeekAgenda(reviewWeek: 2, planWeek: 3))
    let monday = CycleStore(context: sunday.context, calendar: berlin, now: { date("2026-10-19T08:00") })
    #expect(try monday.agenda(cycle) == WeekAgenda(reviewWeek: 2, planWeek: 3))
    try monday.saveWeekReview(cycle, week: 2, good: "Gut", improve: "Fokus")
    #expect(try monday.agenda(cycle) == WeekAgenda(reviewWeek: nil, planWeek: 3))
    try monday.saveWeekGoals(cycle, week: 3, main: [item("7 Posts")], extra: [])
    #expect(try monday.agenda(cycle) == WeekAgenda(reviewWeek: nil, planWeek: nil))
}

@MainActor @Test func noWeekPlanAfterWeek12() throws {
    let (store, cycle) = try cycleStore("2026-12-27T18:00")
    #expect(try store.agenda(cycle) == WeekAgenda(reviewWeek: 12, planWeek: nil))
}

@MainActor @Test func firstWeekHasNothingToReview() throws {
    let (store, cycle) = try cycleStore("2026-10-06T08:00")
    #expect(try store.agenda(cycle) == WeekAgenda(reviewWeek: nil, planWeek: 1))
}

@MainActor @Test func saveWeekGoalsTrimsAndCaps() throws {
    let (store, cycle) = try cycleStore("2026-10-14T08:00")
    let a = item(" A ")
    try store.saveWeekGoals(cycle, week: 2, main: [a, item(" "), item("B")], extra: [item("C")])
    let plan = try #require(try store.weekPlan(cycle, week: 2))
    #expect(plan.mainGoals.map(\.text) == ["A", "B"])
    #expect(plan.extraGoals.map(\.text) == ["C"])
    #expect(plan.startedAt != nil)
    #expect(throws: CycleError.tooManyGoals) {
        try store.saveWeekGoals(cycle, week: 2, main: (1...4).map { item("M\($0)") }, extra: [])
    }
    try store.setWeekGoalDone(true, itemID: a.id, cycle: cycle, week: 2)
    var edited = a
    edited.text = "A2"
    try store.saveWeekGoals(cycle, week: 2, main: [edited], extra: [])
    #expect(plan.mainGoals.first?.id == a.id)
    #expect(plan.mainGoals.first?.done == true)
}

@MainActor @Test func weekGoalDoneToggles() throws {
    let (store, cycle) = try cycleStore("2026-10-14T08:00")
    let x = item("X")
    try store.saveWeekGoals(cycle, week: 2, main: [], extra: [x])
    try store.setWeekGoalDone(true, itemID: x.id, cycle: cycle, week: 2)
    #expect(try store.weekPlan(cycle, week: 2)?.extraGoals.first?.done == true)
    #expect(try store.currentWeekGoals(cycle)?.week == 2)
}

@MainActor @Test func uniquePlanPerWeek() throws {
    let (store, cycle) = try cycleStore("2026-10-14T08:00")
    let a = try store.weekPlanDraft(cycle, week: 2)
    let b = try store.weekPlanDraft(cycle, week: 2)
    #expect(a === b)
    #expect(try store.context.fetchCount(FetchDescriptor<WeekPlan>()) == 1)
}
