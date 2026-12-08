import Foundation

public struct MetricStatus: Equatable, Sendable {
    public var current: Double?
    /// 0…1
    public var progress: Double
    public var met: Bool
    /// "Soll bis heute" – only for "mindestens" metrics that grow over the cycle.
    public var expectedToday: Double?

    public init(current: Double?, progress: Double, met: Bool, expectedToday: Double?) {
        self.current = current
        self.progress = progress
        self.met = met
        self.expectedToday = expectedToday
    }
}

public enum GoalStatus: Equatable, Sendable {
    case reached, partly(met: Int, of: Int), onTrack, behind

    public var label: String {
        switch self {
        case .reached: "erreicht"
        case .partly(let met, let of): "\(met) von \(of) erreicht"
        case .onTrack: "auf Kurs"
        case .behind: "hinter Plan"
        }
    }
}

public enum MetricEngine {
    /// `start` is the metric's start, or the first measured value when the metric has none.
    /// `days`: length of the cycle before Woche 13 (84).
    public static func status(_ metric: Metric, current: Double?, start: Double?, dayIndex: Int,
                              days: Int = CycleCalendar.defaultWeeks * 7) -> MetricStatus {
        guard let current else {
            return MetricStatus(current: nil, progress: 0, met: false, expectedToday: expected(metric, start: start, dayIndex: dayIndex, days: days))
        }
        switch metric.direction {
        case .atMost:
            let met = current <= metric.target
            return MetricStatus(current: current, progress: met ? 1 : clamp(metric.target / current), met: met, expectedToday: nil)
        case .atLeast:
            let s = start ?? 0
            let met = current >= metric.target
            let progress = metric.target == s ? (met ? 1 : 0) : clamp((current - s) / (metric.target - s))
            return MetricStatus(current: current, progress: progress, met: met,
                                expectedToday: expected(metric, start: start, dayIndex: dayIndex, days: days))
        }
    }

    /// Reached when all metrics are met; otherwise each metric must be met or at/above its Soll.
    public static func goalStatus(_ statuses: [MetricStatus]) -> GoalStatus {
        let metCount = statuses.filter(\.met).count
        if !statuses.isEmpty, metCount == statuses.count { return .reached }
        if statuses.count > 1, metCount > 0 { return .partly(met: metCount, of: statuses.count) }
        let onTrack = statuses.allSatisfy { s in
            if s.met { return true }
            guard let expected = s.expectedToday, let current = s.current else { return false }
            return current >= expected
        }
        return onTrack ? .onTrack : .behind
    }

    static func expected(_ metric: Metric, start: Double?, dayIndex: Int, days: Int) -> Double? {
        guard metric.direction == .atLeast, metric.source != .goalAverage, let start else { return nil }
        let day = Double(min(max(dayIndex, 0), days))
        return start + (metric.target - start) * day / Double(days)
    }

    static func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
}
