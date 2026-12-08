import Foundation
import SwiftData
import Testing
@testable import ZieleCore

private let cal = CycleCalendar(start: day("2026-10-05"), calendar: berlin)

@Test func dayIndexAndWeek() {
    #expect(cal.dayIndex(day("2026-10-05")) == 1)
    #expect(cal.week(of: day("2026-10-05")) == 1)
    #expect(cal.dayIndex(day("2026-10-14")) == 10)
    #expect(cal.week(of: day("2026-10-14")) == 2)
    #expect(cal.dayIndex(day("2026-12-27")) == 84)
    #expect(cal.week(of: day("2026-12-27")) == 12)
    #expect(cal.dayIndex(day("2026-12-28")) == 85)
    #expect(cal.week(of: day("2026-12-28")) == 13)
    #expect(cal.dayIndex(day("2027-01-03")) == 91)
    #expect(cal.week(of: day("2027-01-03")) == 13)
    #expect(cal.week(of: day("2027-01-04")) == nil)
    #expect(cal.week(of: day("2026-10-04")) == nil)
    #expect(cal.lastDay == day("2026-12-27"))
    #expect(cal.week13End == day("2027-01-03"))
}

@Test func stateTransitions() {
    #expect(cal.state(on: day("2026-10-04")) == .planned)
    #expect(cal.state(on: day("2026-10-05")) == .active)
    #expect(cal.state(on: day("2026-12-27")) == .active)
    #expect(cal.state(on: day("2026-12-28")) == .week13)
    #expect(cal.state(on: day("2027-01-03")) == .week13)
    #expect(cal.state(on: day("2027-01-04")) == .ended)
}

@Test func windowOfWeek2() {
    let w = cal.window(week: 2)
    #expect(w.days.first == day("2026-10-12"))
    #expect(w.days.last == day("2026-10-18"))
}

@Test func mondayHelper() {
    #expect(CycleCalendar.monday(onOrBefore: day("2026-10-14"), calendar: berlin) == day("2026-10-12"))
    #expect(CycleCalendar.monday(onOrBefore: day("2026-10-12"), calendar: berlin) == day("2026-10-12"))
    #expect(CycleCalendar.monday(onOrBefore: day("2026-10-18"), calendar: berlin) == day("2026-10-12"))
}

@MainActor @Test func modelsInsertInMemory() throws {
    let store = makeStore()
    let ctx = store.context
    ctx.insert(Cycle())
    ctx.insert(Goal())
    ctx.insert(Tactic())
    ctx.insert(TacticLog())
    try ctx.save()
    #expect(try ctx.fetchCount(FetchDescriptor<Cycle>()) == 1)
    #expect(try ctx.fetchCount(FetchDescriptor<Goal>()) == 1)
    #expect(try ctx.fetchCount(FetchDescriptor<Tactic>()) == 1)
    #expect(try ctx.fetchCount(FetchDescriptor<TacticLog>()) == 1)
}
