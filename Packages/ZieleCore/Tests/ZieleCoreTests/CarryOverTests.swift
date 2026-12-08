import Foundation
import SwiftData
import Testing
@testable import ZieleCore

@Test func carryFillsSlotsAndReturnsOverflow() {
    let target = DayPlan(dateKey: "2026-10-15")
    target.secondary = [item("X"), item("Y")]
    let goal = OpenItem(role: .secondary, item: item("Gym"))
    let todo = OpenItem(role: .todo, item: item("Mail"))
    let overflow = CarryOver.apply([goal, todo], into: target)
    #expect(overflow.map(\.text) == ["Gym"])
    #expect(target.secondary.map(\.text) == ["X", "Y"])
    #expect(target.todos.map(\.text) == ["Mail"])
}

@Test func carriedMainBecomesMainIfFree() {
    let empty = DayPlan(dateKey: "2026-10-15")
    _ = CarryOver.apply([OpenItem(role: .main, item: item("Reel"))], into: empty)
    #expect(empty.main?.text == "Reel")

    let taken = DayPlan(dateKey: "2026-10-15")
    taken.main = item("Schon da")
    _ = CarryOver.apply([OpenItem(role: .main, item: item("Reel"))], into: taken)
    #expect(taken.main?.text == "Schon da")
    #expect(taken.secondary.map(\.text) == ["Reel"])
}

@Test func carriedCopiesResetDoneAndKeepID() {
    let target = DayPlan(dateKey: "2026-10-15")
    let original = item("Mail", done: true)
    _ = CarryOver.apply([OpenItem(role: .todo, item: original)], into: target)
    #expect(target.todos.first?.id == original.id)
    #expect(target.todos.first?.done == false)
}

@MainActor @Suite struct CloseDayTests {
    let store = makeStore()
    let today = day("2026-10-14")
    let tomorrow = day("2026-10-15")
    let mail = item("Mail")

    init() throws {
        try store.startDay(today, main: item("Reel", done: true), secondary: [], todos: [mail, item("Wäsche")])
    }

    @Test func closeDaySavesReflectionAndCarries() throws {
        let input = ReflectionInput(good: "Fokus", grateful: "Sonne", improve: "Früher starten", noteForTomorrow: "Gym buchen")
        let overflow = try store.closeDay(today, input, carry: [mail.id])
        #expect(overflow.isEmpty)
        let reflection = try #require(try store.reflection(for: today))
        #expect(reflection.good == "Fokus")
        #expect(reflection.noteForTomorrow == "Gym buchen")
        #expect(reflection.closedAt == date("2026-10-14T08:00"))
        let next = try #require(try store.plan(for: tomorrow))
        #expect(next.todos.map(\.id) == [mail.id])
        #expect(next.todos.first?.done == false)
        #expect(next.startedAt == nil)
        #expect(try store.plan(for: today)?.todos.count == 2) // source unchanged
    }

    @Test func closeDayTwiceDoesNotDuplicateCarry() throws {
        try store.closeDay(today, ReflectionInput(good: "1", grateful: "", improve: "", noteForTomorrow: ""), carry: [mail.id])
        try store.closeDay(today, ReflectionInput(good: "2", grateful: "", improve: "", noteForTomorrow: ""), carry: [mail.id])
        #expect(try store.plan(for: tomorrow)?.todos.count == 1)
        #expect(try store.reflection(for: today)?.good == "2")
        let raw = today.rawValue
        let count = try store.context.fetchCount(FetchDescriptor<DayReflection>(predicate: #Predicate { $0.dateKey == raw }))
        #expect(count == 1)
    }

    @Test func doneItemsAreNeverCarried() throws {
        try store.setDone(true, itemID: mail.id, on: today)
        try store.closeDay(today, ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: ""), carry: [mail.id])
        #expect(try store.plan(for: tomorrow)?.todos.isEmpty ?? true)
    }

    @Test func noteFromYesterday() throws {
        try store.closeDay(today, ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: " Früher starten "), carry: [])
        #expect(try store.noteFromYesterday(for: tomorrow) == "Früher starten")
        #expect(try store.noteFromYesterday(for: today) == nil)
    }

    @Test func blankNoteIsNil() throws {
        try store.closeDay(today, ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: "  "), carry: [])
        #expect(try store.noteFromYesterday(for: tomorrow) == nil)
    }
}

@MainActor @Test func sundayCarriesIntoNextWeek() throws {
    let store = makeStore(now: "2026-10-18T21:00")
    let todo = item("Mail")
    try store.startDay(day("2026-10-18"), main: item("Reel"), secondary: [], todos: [todo])
    try store.closeDay(day("2026-10-18"), ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: ""), carry: [todo.id])
    #expect(try store.plan(for: day("2026-10-19"))?.todos.map(\.id) == [todo.id])
}

@MainActor @Test func closingOutsideWindowThrows() throws {
    let store = makeStore()
    #expect(throws: PlanError.notEditable) {
        try store.closeDay(day("2026-10-11"), ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: ""), carry: [])
    }
}
