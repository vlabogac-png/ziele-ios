import Foundation

public struct SuggestedMetric: Equatable, Sendable {
    public var title: String
    public var unit: String
    public var start: Double
    public var target: Double
    public var direction: MetricDirection

    public init(title: String, unit: String, start: Double, target: Double, direction: MetricDirection) {
        self.title = title
        self.unit = unit
        self.start = start
        self.target = target
        self.direction = direction
    }
}

public struct SuggestedTactic: Equatable, Sendable {
    public var title: String
    public var schedule: Schedule
    public var kind: TacticKind
    public var unit: String
    public var target: Double?

    public init(title: String, schedule: Schedule, kind: TacticKind, unit: String, target: Double?) {
        self.title = title
        self.schedule = schedule
        self.kind = kind
        self.unit = unit
        self.target = target
    }
}

public struct SuggestedGoal: Equatable, Sendable {
    public var title: String
    public var metrics: [SuggestedMetric]
    public var tactics: [SuggestedTactic]

    public init(title: String, metrics: [SuggestedMetric], tactics: [SuggestedTactic]) {
        self.title = title
        self.metrics = metrics
        self.tactics = tactics
    }
}

/// Checks what the on-device model suggested. Anything implausible is dropped, never repaired.
public enum SuggestionValidator {
    /// Max. ±1 kg per week over 12 weeks.
    static let maxWeightChange = 12.0

    public static func questions(_ questions: [CoachQuestion]) -> [CoachQuestion] {
        var seen = Set<String>()
        let usable: [CoachQuestion] = questions.compactMap { q in
            let text = q.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, seen.insert(key(text)).inserted else { return nil }
            var optionKeys = Set<String>()
            let options = q.options
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && optionKeys.insert(key($0)).inserted }
                .prefix(4)
            guard options.count >= 2 else { return nil }
            return CoachQuestion(text: text, options: Array(options))
        }
        return usable.count >= 3 ? Array(usable.prefix(5)) : []
    }

    public static func goals(_ goals: [SuggestedGoal], maxGoals: Int = CycleLimits.goals) -> [SuggestedGoal] {
        var seenGoals = Set<String>()
        var result: [SuggestedGoal] = []
        for goal in goals {
            let title = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, seenGoals.insert(key(title)).inserted else { continue }
            let metrics = Array(dedupe(goal.metrics.filter(isValid), by: \.title).prefix(CycleLimits.metricsPerGoal))
            let tactics = Array(dedupe(goal.tactics.filter(isValid), by: \.title).prefix(CycleLimits.onboardingTacticsPerGoal))
            guard !metrics.isEmpty, !tactics.isEmpty else { continue }
            result.append(SuggestedGoal(title: title, metrics: metrics, tactics: tactics))
            if result.count == maxGoals { break }
        }
        return result
    }

    static func isValid(_ m: SuggestedMetric) -> Bool {
        guard !m.title.trimmingCharacters(in: .whitespaces).isEmpty,
              !m.unit.trimmingCharacters(in: .whitespaces).isEmpty,
              m.start >= 0, m.target >= 0, m.start != m.target else { return false }
        let isBodyWeight = m.unit.lowercased() == "kg" && m.title.lowercased().contains("gewicht")
        return !isBodyWeight || abs(m.target - m.start) <= maxWeightChange
    }

    static func isValid(_ t: SuggestedTactic) -> Bool {
        guard !t.title.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        if t.schedule.kind == .perWeek { return (1...6).contains(t.schedule.timesPerWeek) }
        if let target = t.target, target < 0 { return false }
        return true
    }

    private static func dedupe<T>(_ items: [T], by title: KeyPath<T, String>) -> [T] {
        var seen = Set<String>()
        return items.filter { seen.insert(key($0[keyPath: title])).inserted }
    }

    private static func key(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
