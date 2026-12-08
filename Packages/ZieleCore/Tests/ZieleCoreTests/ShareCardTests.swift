import Foundation
import Testing
@testable import ZieleCore

@MainActor @Suite struct ShareCardTests {
    @Test func runningWeekMarksFuture() throws {
        let store = makeCycleStore()
        let (cycle, _, tactics) = try makeCycle(store, tactics: [checkTactic("1 Post")])
        try store.setDone(true, tactic: tactics[0], on: day("2026-10-12"))
        let card = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "")
        #expect(card.tactics.map(\.cells) == [[.done, .open, .open, .future, .future, .future, .future]])
        #expect(card.running)
        #expect(card.dayIndex == 3)
        #expect(card.period == "12.–18.10.2026")
        #expect(card.cycleNumber == 1)
        #expect(card.week == 1)
    }

    @Test func pastWeekHasNoFuture() throws {
        let stores = makeStores(now: "2026-10-20T08:00")
        let (cycle, _, _) = try makeCycle(stores.cycles, tactics: [checkTactic("1 Post")])
        let card = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: stores.cycles, handle: "")
        #expect(!card.running)
        #expect(card.dayIndex == 7)
        #expect(!card.tactics[0].cells.contains(.future))
    }

    @Test func cellsInactiveOutsidePeriod() throws {
        let store = makeCycleStore()
        let (cycle, _, tactics) = try makeCycle(store, tactics: [checkTactic("Gym")])
        try store.pause(tactics[0])
        let card = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "")
        #expect(card.tactics[0].cells == [.open, .open, .inactive, .inactive, .inactive, .inactive, .inactive])
    }

    @Test func noWeekGoalsWithoutStartedPlan() throws {
        let store = makeCycleStore()
        let (cycle, _, _) = try makeCycle(store, tactics: [checkTactic("1 Post")])
        #expect(try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "").weekGoals.isEmpty)
        try store.saveWeekGoals(cycle, week: 1, main: [item("A")], extra: [item("B")])
        let id = try #require(try store.weekPlan(cycle, week: 1)?.mainGoals.first?.id)
        try store.setWeekGoalDone(true, itemID: id, cycle: cycle, week: 1)
        let goals = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "").weekGoals
        #expect(goals == [ShareWeekGoal(text: "A", done: true, main: true), ShareWeekGoal(text: "B", done: false, main: false)])
    }

    @Test func goalsCarryMetricValues() throws {
        let store = makeCycleStore(now: "2026-10-15T20:00")
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        let card = try ShareCardBuilder.card(cycle: cycle, week: 2, cycles: store, handle: "")
        let body = try #require(card.goals.first { $0.title == "Körper" })
        let waist = try #require(body.metrics.first { $0.title == "Taille" })
        #expect(waist.current == 85)
        #expect(waist.target == 87)
        #expect(waist.unit == "cm")
        #expect(waist.met)
        #expect(card.score != nil)
    }

    @Test func truncatesTacticsOnly() throws {
        let store = makeCycleStore()
        let (cycle, _, _) = try makeCycle(store, tactics: (1...12).map { checkTactic("T\($0)") })
        let card = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "", maxTactics: 10)
        #expect(card.tactics.count == 10)
        #expect(card.hiddenTactics == 2)
        #expect(card.goals.count == 1)
    }

    /// The renderer cuts tactics (never goals) when the card would shrink below its minimum scale.
    @Test func limitingTacticsKeepsGoalsAndCountsHidden() throws {
        let store = makeCycleStore()
        let (cycle, _, _) = try makeCycle(store, tactics: (1...12).map { checkTactic("T\($0)") })
        let card = try ShareCardBuilder.card(cycle: cycle, week: 1, cycles: store, handle: "", maxTactics: 10)
        let cut = card.limitingTactics(to: 6)
        #expect(cut.tactics.map(\.title) == ["T1", "T2", "T3", "T4", "T5", "T6"])
        #expect(cut.hiddenTactics == 6)
        #expect(cut.goals == card.goals)
        #expect(card.limitingTactics(to: 20) == card)
    }

    @Test func handleFormatting() {
        #expect(ShareCardBuilder.formatHandle(" vladik ") == "@vladik")
        #expect(ShareCardBuilder.formatHandle("@vladik") == "@vladik")
        #expect(ShareCardBuilder.formatHandle("  ") == "")
    }

    @Test func periodAcrossYears() {
        let window = WeekWindow.containing(day("2026-12-28"), anchor: day("2026-12-28"), calendar: berlin)
        #expect(ShareCardBuilder.period(window) == "28.12.2026–03.01.2027")
        let same = WeekWindow.containing(day("2026-10-12"), anchor: day("2026-10-12"), calendar: berlin)
        #expect(ShareCardBuilder.period(same) == "12.–18.10.2026")
    }
}
