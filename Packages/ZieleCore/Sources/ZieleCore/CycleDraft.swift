import Foundation

public enum CycleError: Error, Equatable {
    case tooManyGoals, tooManyMetrics, tooManyTactics, emptyTitle, invalidMetric, notMonday
    case hasEntries, notEditable, noCycle, alreadySeeded, startOutOfRange
}

public enum CycleLimits {
    public static let goals = 3
    public static let metricsPerGoal = 3
    public static let onboardingTacticsPerGoal = 5
    public static let softTacticsPerGoal = 3
    public static let softTacticsTotal = 8
}

public struct TacticDraft: Equatable, Sendable {
    public var title: String
    public var kind: TacticKind
    public var unit: String
    public var valueMode: ValueMode
    public var schedule: Schedule
    public var target: Double?

    public init(title: String, kind: TacticKind, unit: String, valueMode: ValueMode, schedule: Schedule, target: Double?) {
        self.title = title
        self.kind = kind
        self.unit = unit
        self.valueMode = valueMode
        self.schedule = schedule
        self.target = target
    }
}

public struct GoalDraft: Equatable, Sendable {
    public var title: String
    public var metrics: [Metric]
    public var tactics: [TacticDraft]

    public init(title: String, metrics: [Metric], tactics: [TacticDraft]) {
        self.title = title
        self.metrics = metrics
        self.tactics = tactics
    }
}

/// Links metric `metric` of goal `goal` to tactic `tactic` of the same goal.
public struct MetricLink: Equatable, Sendable {
    public var goal: Int
    public var metric: Int
    public var tactic: Int

    public init(goal: Int, metric: Int, tactic: Int) {
        self.goal = goal
        self.metric = metric
        self.tactic = tactic
    }
}

/// A question the coach asks during onboarding, with answer chips.
public struct CoachQuestion: Equatable, Sendable {
    public var text: String
    public var options: [String]

    public init(text: String, options: [String]) {
        self.text = text
        self.options = options
    }
}

/// Everything onboarding collects before the cycle is created.
public struct CycleDraft: Equatable, Sendable {
    public var start: DayKey
    public var vision: String
    public var threeYearVision: String
    public var goals: [GoalDraft]
    public var metricLinks: [MetricLink]

    public init(start: DayKey, vision: String, threeYearVision: String, goals: [GoalDraft], metricLinks: [MetricLink] = []) {
        self.start = start
        self.vision = vision
        self.threeYearVision = threeYearVision
        self.goals = goals
        self.metricLinks = metricLinks
    }

    public func validate(enforceOnboardingLimits: Bool) throws {
        guard goals.count <= CycleLimits.goals else { throw CycleError.tooManyGoals }
        for goal in goals {
            try Self.validate(title: goal.title)
            guard goal.metrics.count <= CycleLimits.metricsPerGoal else { throw CycleError.tooManyMetrics }
            if enforceOnboardingLimits, goal.tactics.count > CycleLimits.onboardingTacticsPerGoal {
                throw CycleError.tooManyTactics
            }
            for metric in goal.metrics { try Self.validate(metric) }
            for tactic in goal.tactics { try Self.validate(title: tactic.title) }
        }
    }

    static func validate(title: String) throws {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw CycleError.emptyTitle }
    }

    static func validate(_ metric: Metric) throws {
        try validate(title: metric.title)
        if let start = metric.start, start == metric.target { throw CycleError.invalidMetric }
    }
}
