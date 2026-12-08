import Foundation

public struct TacticWeekLine: Equatable, Sendable {
    public var tacticUID: UUID
    public var title: String
    public var percent: Int?
}

/// The automatic part of the Wochenreview.
public struct WeekReviewSummary: Equatable, Sendable {
    public var score: Int?
    /// ≥ 85 %
    public var won: Bool
    public var perTactic: [TacticWeekLine]
    public var daysPlanned: Int
    public var mainsDone: Int
    public var mainsPlanned: Int
}

@MainActor
public enum WeekReview {
    public static let winThreshold = 85
    public static let habitThreshold = 80
    public static let habitWeeks = 4
    public static let weakThreshold = 65

    public static func summary(cycle: Cycle, week: Int, days: DayStore, cycles: CycleStore) throws -> WeekReviewSummary {
        let scores = try cycles.weekScores(cycle: cycle, week: week)
        let lines = try cycles.allTactics(of: cycle, includeEnded: true).compactMap { t -> TacticWeekLine? in
            guard let s = scores.perTactic[t.uid], s.planned > 0 || s.done > 0 else { return nil }
            return TacticWeekLine(tacticUID: t.uid, title: t.title, percent: s.percent)
        }
        let window = cycles.calendar(for: cycle).window(week: week)
        let started = try days.plans(in: window).values.filter { $0.startedAt != nil }
        let score = scores.total.percent
        return WeekReviewSummary(score: score, won: (score ?? 0) >= winThreshold, perTactic: lines,
                                 daysPlanned: started.count,
                                 mainsDone: started.filter { $0.main?.done == true }.count,
                                 mainsPlanned: started.count)
    }

    /// A Gewohnheiten goal (Kennzahl "Ø der Taktiken") whose every active tactic had ≥ 80 %
    /// in each of the last 4 weeks.
    public static func newHabitHint(cycle: Cycle, week: Int, cycles: CycleStore) throws -> Goal? {
        guard week >= habitWeeks else { return nil }
        let weeks = (week - habitWeeks + 1)...week
        let weekly = try weeks.map { try cycles.weekScores(cycle: cycle, week: $0).perTactic }
        for goal in try cycles.goals(of: cycle) where goal.metrics.contains(where: { $0.source == .goalAverage }) {
            let tactics = try cycles.tactics(of: goal)
            guard !tactics.isEmpty else { continue }
            let stable = tactics.allSatisfy { t in
                weekly.allSatisfy { scores in
                    guard let s = scores[t.uid], s.planned > 0, let p = s.percent else { return false }
                    return p >= habitThreshold
                }
            }
            if stable { return goal }
        }
        return nil
    }

    /// Score below 65 % in this week and the one before.
    public static func reduceHint(cycle: Cycle, week: Int, cycles: CycleStore) throws -> Bool {
        guard week >= 2 else { return false }
        return try [week - 1, week].allSatisfy { w in
            guard let p = try cycles.weekScores(cycle: cycle, week: w).total.percent else { return false }
            return p < weakThreshold
        }
    }
}
