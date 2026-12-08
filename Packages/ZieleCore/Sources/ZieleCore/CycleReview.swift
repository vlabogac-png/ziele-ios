import Foundation

public struct MetricResult: Equatable, Sendable {
    public var metric: Metric
    public var status: MetricStatus
}

/// A goal at the end of the cycle: each Kennzahl's result against its target.
public struct GoalResult: Equatable, Sendable {
    public var title: String
    public var metrics: [MetricResult]
    /// All Kennzahlen met (a goal without Kennzahlen is not "reached").
    public var reached: Bool
}

extension CycleStore {
    public func cycleResults(_ cycle: Cycle) throws -> [GoalResult] {
        try goals(of: cycle).map { goal in
            let metrics = try goal.metrics.map { MetricResult(metric: $0, status: try status(of: $0, in: goal, cycle: cycle)) }
            return GoalResult(title: goal.title, metrics: metrics,
                              reached: !metrics.isEmpty && metrics.allSatisfy(\.status.met))
        }
    }

    public func saveCycleReview(_ cycle: Cycle, good: String, blocked: String, takeaway: String) throws {
        cycle.reviewGood = good.trimmingCharacters(in: .whitespacesAndNewlines)
        cycle.reviewBlocked = blocked.trimmingCharacters(in: .whitespacesAndNewlines)
        cycle.reviewTakeaway = takeaway.trimmingCharacters(in: .whitespacesAndNewlines)
        cycle.reviewedAt = currentDate
        try context.save()
    }

    /// The Monday after Woche 13 (day 92).
    public func nextCycleStart(after cycle: Cycle) -> DayKey {
        calendar(for: cycle).week13End.adding(days: 1, calendar: calendar)
    }
}
