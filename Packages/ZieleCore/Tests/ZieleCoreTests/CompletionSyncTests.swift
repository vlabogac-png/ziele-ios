import Foundation
import Testing
@testable import ZieleCore

@MainActor @Suite struct CompletionSyncTests {
    let stores = makeStores()
    let today = day("2026-10-14")

    private func setup(_ draft: TacticDraft) throws -> (Tactic, PlanItem) {
        let tactic = try makeCycle(stores.cycles, tactics: [draft]).tactics[0]
        let main = PlanItem(text: tactic.title, tacticID: tactic.uid)
        try stores.days.startDay(today, main: main, secondary: [], todos: [])
        return (tactic, main)
    }

    @Test func planItemTicksTactic() throws {
        let (tactic, main) = try setup(checkTactic("1 Post"))
        try CompletionSync.setPlanItem(true, itemID: main.id, on: today, days: stores.days, cycles: stores.cycles)
        #expect(try stores.cycles.isDone(tactic, on: today))
        #expect(try stores.days.plan(for: today)?.main?.done == true)
        try CompletionSync.setPlanItem(false, itemID: main.id, on: today, days: stores.days, cycles: stores.cycles)
        #expect(try !stores.cycles.isDone(tactic, on: today))
    }

    @Test func tacticTicksPlanItem() throws {
        let (tactic, _) = try setup(checkTactic("1 Post"))
        try CompletionSync.setTactic(true, tactic: tactic, on: today, days: stores.days, cycles: stores.cycles)
        #expect(try stores.days.plan(for: today)?.main?.done == true)
    }

    @Test func valueTacticNotTouchedByPlanItem() throws {
        let (tactic, main) = try setup(valueTactic("Protein", unit: "g", mode: .sum, target: 140))
        try CompletionSync.setPlanItem(true, itemID: main.id, on: today, days: stores.days, cycles: stores.cycles)
        #expect(try stores.cycles.log(tactic, on: today) == nil)
        #expect(try stores.days.plan(for: today)?.main?.done == true)
    }
}
