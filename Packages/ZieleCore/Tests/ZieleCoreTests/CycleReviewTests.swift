import Foundation
import Testing
@testable import ZieleCore

@MainActor @Suite struct CycleReviewTests {
    @Test func nextStartIsMondayAfterWeek13() throws {
        let store = makeCycleStore()
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        #expect(store.nextCycleStart(after: cycle) == day("2027-01-04"))
    }

    @Test func resultsReachedFlags() throws {
        let store = makeCycleStore()
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        let results = try store.cycleResults(cycle)
        #expect(results.map(\.title) == ["90 Posts", "Körper", "Gewohnheiten an 80 % der Tage"])
        #expect(results[0].reached == false)
        #expect(results[1].metrics.map(\.metric.title) == ["Gewicht", "Taille", "Klimmzüge"])
        #expect(results[1].metrics[1].status.met)   // Taille 85 ≤ 87
        #expect(results[1].reached == false)
    }

    @Test func reviewSaved() throws {
        let store = makeCycleStore()
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        try store.saveCycleReview(cycle, good: " Konstanz ", blocked: "Krank", takeaway: "Weniger Taktiken")
        #expect(cycle.reviewGood == "Konstanz")
        #expect(cycle.reviewBlocked == "Krank")
        #expect(cycle.reviewTakeaway == "Weniger Taktiken")
        #expect(cycle.reviewedAt != nil)
    }

    /// Review tab keeps showing cycle 1's Woche 13 after cycle 2 is planned.
    @Test func startedCycleSkipsPlannedNext() throws {
        let seedStore = makeCycleStore()
        let first = try DeveloperSeed.applyZyklus1(cycles: seedStore)
        let week13 = CycleStore(context: seedStore.context, calendar: berlin, now: { date("2026-12-30T10:00") })
        let second = try week13.createCycle(draft(start: week13.nextCycleStart(after: first).rawValue,
                                                  goals: [GoalDraft(title: "Neu", metrics: [countMetric()], tactics: [checkTactic("T")])]))
        #expect(try week13.startedCycle()?.uid == first.uid)
        let started = CycleStore(context: seedStore.context, calendar: berlin, now: { date("2027-01-04T08:00") })
        #expect(try started.startedCycle()?.uid == second.uid)
    }

    @Test func nextCycleCanBePlannedInWeek13() throws {
        let seedStore = makeCycleStore()
        let first = try DeveloperSeed.applyZyklus1(cycles: seedStore)
        let week13 = CycleStore(context: seedStore.context, calendar: berlin, now: { date("2026-12-30T10:00") })
        let start = week13.nextCycleStart(after: first)
        let second = try week13.createCycle(draft(start: start.rawValue, goals: [GoalDraft(title: "Neu", metrics: [countMetric()], tactics: [checkTactic("T")])]))
        #expect(second.number == 2)
        #expect(week13.calendar(for: second).state(on: week13.today) == .planned)
        #expect(try week13.currentCycle()?.uid == second.uid)
    }
}
