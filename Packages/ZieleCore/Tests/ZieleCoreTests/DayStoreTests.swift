import Foundation
import SwiftData
import Testing
@testable import ZieleCore

@MainActor @Suite struct DayStoreTests {
    let store = makeStore()
    let today = day("2026-10-14")

    @Test func todayFollowsClock() {
        #expect(store.today == today)
        #expect(store.currentDate == date("2026-10-14T08:00"))
        #expect(store.currentWeek.days.first == day("2026-10-12"))
    }

    @Test func draftIsUniquePerDay() throws {
        let a = try store.draft(for: today)
        let b = try store.draft(for: today)
        #expect(a === b)
        let raw = today.rawValue
        let count = try store.context.fetchCount(FetchDescriptor<DayPlan>(predicate: #Predicate { $0.dateKey == raw }))
        #expect(count == 1)
        #expect(a.startedAt == nil)
    }

    @Test func startDaySavesTrimmedItems() throws {
        try store.startDay(today, main: item(" Reel posten "), secondary: [item("Gym")], todos: [item("Wäsche")])
        let plan = try #require(try store.plan(for: today))
        #expect(plan.main?.text == "Reel posten")
        #expect(plan.secondary.map(\.text) == ["Gym"])
        #expect(plan.todos.map(\.text) == ["Wäsche"])
        #expect(plan.startedAt == date("2026-10-14T08:00"))
    }

    @Test func startDayRejectsBlankMain() throws {
        #expect(throws: PlanError.mainRequired) {
            try store.startDay(today, main: item("   "), secondary: [], todos: [])
        }
        #expect(try store.plan(for: today)?.startedAt == nil)
    }

    @Test func startDayDropsBlankRows() throws {
        try store.startDay(today, main: item("Reel"), secondary: [item("Gym"), item(" ")], todos: [item(""), item("Wäsche")])
        let plan = try #require(try store.plan(for: today))
        #expect(plan.secondary.map(\.text) == ["Gym"])
        #expect(plan.todos.map(\.text) == ["Wäsche"])
    }

    @Test func capsEnforced() throws {
        #expect(throws: PlanError.tooManySecondary) {
            try store.startDay(today, main: item("A"), secondary: [item("1"), item("2"), item("3")], todos: [])
        }
        #expect(throws: PlanError.tooManyTodos) {
            try store.startDay(today, main: item("A"), secondary: [], todos: (1...5).map { item("\($0)") })
        }
        // Blanks don't count toward the caps.
        try store.startDay(today, main: item("A"), secondary: [item("1"), item("2"), item(" ")], todos: [])
    }

    @Test func restartKeepsItemIDs() throws {
        let gym = item("Gym", done: true)
        try store.startDay(today, main: item("Reel"), secondary: [gym], todos: [])
        var edited = gym
        edited.text = "Gym Ganzkörper"
        try store.startDay(today, main: item("Reel"), secondary: [edited], todos: [])
        let plan = try #require(try store.plan(for: today))
        #expect(plan.secondary.first?.id == gym.id)
        #expect(plan.secondary.first?.done == true)
        #expect(plan.secondary.first?.text == "Gym Ganzkörper")
    }

    @Test func setDoneTogglesByID() throws {
        let main = item("Reel"), goal = item("Gym"), todo = item("Wäsche")
        try store.startDay(today, main: main, secondary: [goal], todos: [todo])
        for id in [main.id, goal.id, todo.id] {
            try store.setDone(true, itemID: id, on: today)
        }
        let plan = try #require(try store.plan(for: today))
        #expect(plan.main?.done == true)
        #expect(plan.secondary.first?.done == true)
        #expect(plan.todos.first?.done == true)
        try store.setDone(false, itemID: todo.id, on: today)
        #expect(try store.plan(for: today)?.todos.first?.done == false)
    }

    @Test func editableWindow() {
        #expect(store.isEditable(day("2026-10-12")))
        #expect(store.isEditable(day("2026-10-14")))
        #expect(!store.isEditable(day("2026-10-11")))
        #expect(!store.isEditable(day("2026-10-15")))
    }

    @Test func writesOutsideWindowThrow() throws {
        let past = day("2026-10-11")
        #expect(throws: PlanError.notEditable) {
            try store.startDay(past, main: item("A"), secondary: [], todos: [])
        }
        #expect(throws: PlanError.notEditable) {
            try store.setDone(true, itemID: UUID(), on: past)
        }
    }

    @Test func plansInWeek() throws {
        try store.startDay(day("2026-10-12"), main: item("Mo"), secondary: [], todos: [])
        try store.startDay(today, main: item("Mi"), secondary: [], todos: [])
        let plans = try store.plans(in: store.currentWeek)
        #expect(Set(plans.keys) == [day("2026-10-12"), today])
    }
}
