import Foundation
import Testing
@testable import ZieleCore

private func plan(main: PlanItem?, secondary: [PlanItem] = [], todos: [PlanItem] = [], started: Bool = true) -> DayPlan {
    let p = DayPlan(dateKey: "2026-10-14")
    p.main = main
    p.secondary = secondary
    p.todos = todos
    p.startedAt = started ? date("2026-10-14T08:00") : nil
    return p
}

@Test func summaryCountsLikeMockup() {
    let s = DaySummary(plan(main: item("Reel", done: true),
                            secondary: [item("Gym", done: true), item("Probetraining")],
                            todos: [item("Kreatin", done: true), item("Wäsche", done: true), item("Mail")]))
    #expect(s.mainDone)
    #expect(s.done == 4)
    #expect(s.total == 6)
    #expect(s.open.map(\.item.text) == ["Probetraining", "Mail"])
    #expect(s.open.map(\.role) == [.secondary, .todo])
}

@Test func openListsMainFirst() {
    let s = DaySummary(plan(main: item("Reel"), todos: [item("Mail")]))
    #expect(!s.mainDone)
    #expect(s.open.map(\.role) == [.main, .todo])
}

@MainActor @Test func weekOverviewCounts() {
    let week = WeekWindow.containing(day("2026-10-14"), anchor: nil, calendar: berlin)
    let plans: [DayKey: DayPlan] = [
        day("2026-10-12"): plan(main: item("A", done: true)),
        day("2026-10-13"): plan(main: item("B")),
        day("2026-10-14"): plan(main: item("C", done: true)),
        day("2026-10-15"): plan(main: nil, todos: [item("carried")], started: false),
    ]
    let o = WeekOverview(week: week, plans: plans)
    #expect(o.plannedDays == 3)
    #expect(o.mainsDone == 2)
    #expect(o.days == week.days)
}
