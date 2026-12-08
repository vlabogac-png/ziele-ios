import Foundation
import Testing
@testable import ZieleCore

@MainActor @Suite struct DeveloperSeedTests {
    let store = makeCycleStore()   // today 2026-10-14

    @Test func seedCreatesStructure() throws {
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        #expect(cycle.startKey == "2026-10-05")
        let goals = try store.goals(of: cycle)
        #expect(goals.map(\.title) == ["90 Posts", "Körper", "Gewohnheiten an 80 % der Tage"])
        #expect(try goals.map { try store.tactics(of: $0).count } == [1, 6, 2])
        let all = try store.allTactics(of: cycle)
        let byTitle = Dictionary(uniqueKeysWithValues: all.map { ($0.title, $0) })
        #expect(byTitle["Klimmzüge"]?.periods.first?.fromKey == "2026-10-14")
        #expect(byTitle["Kalte Dusche"]?.periods.first?.fromKey == "2026-10-14")
        #expect(byTitle["Gym"]?.periods.first?.fromKey == "2026-10-05")
        #expect(byTitle["Gym"]?.periods.first?.schedule == .perWeek(5))
        #expect(byTitle["Protein"]?.valueMode == .sum)
        #expect(goals[1].metrics.map(\.title) == ["Gewicht", "Taille", "Klimmzüge"])
        #expect(goals[1].metrics.allSatisfy { $0.tacticUID != nil })
    }

    @Test func seedWeek1Score() throws {
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        let week1 = try store.weekScores(cycle: cycle, week: 1)
        #expect(week1.total.planned == 47)
        #expect(week1.total.done == 40)
        #expect(week1.total.percent == 85)
    }

    @Test func seedMetrics() throws {
        let cycle = try DeveloperSeed.applyZyklus1(cycles: store)
        let goals = try store.goals(of: cycle)
        #expect(try store.status(of: goals[0].metrics[0], in: goals[0], cycle: cycle).current == 9)
        #expect(try store.status(of: goals[1].metrics[0], in: goals[1], cycle: cycle).current == 78.0)
        let waist = try store.status(of: goals[1].metrics[1], in: goals[1], cycle: cycle)
        #expect(waist.current == 85 && waist.met)
    }

    @Test func seedTwiceFails() throws {
        _ = try DeveloperSeed.applyZyklus1(cycles: store)
        #expect(throws: CycleError.alreadySeeded) { try DeveloperSeed.applyZyklus1(cycles: store) }
    }
}
