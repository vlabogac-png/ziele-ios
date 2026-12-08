import Foundation

/// State and rules of the guided onboarding (spec 2026-10-16 §5): pages, limits, and the cycle draft.
public struct OnboardingFlow: Equatable, Sendable {
    public enum Page: Equatable, Hashable, Sendable { case welcome, vision, goals, goal(Int), plan }

    public struct MetricChoice: Equatable, Sendable {
        public var target: Double
        public var unit: String

        public init(target: Double, unit: String) {
            self.target = target
            self.unit = unit
        }
    }

    public struct TacticChoice: Equatable, Sendable {
        public var title: String
        public var schedule: Schedule
        public var selected: Bool
        public var kind: TacticKind = .check
        public var unit: String = ""
        public var valueMode: ValueMode = .replace

        public init(title: String, schedule: Schedule, selected: Bool) {
            self.title = title
            self.schedule = schedule
            self.selected = selected
        }
    }

    public struct GoalChoice: Equatable, Sendable {
        public var title: String
        /// Empty = not countable: the goal is measured by how often its tactics are done.
        public var metrics: [MetricChoice]
        public var tactics: [TacticChoice]
        public var metricSuggestions: [MetricChoice]
    }

    /// Suggested tactics ticked when a goal is chosen.
    public static let preselectedTactics = 2
    /// From this many tactics in total the hint warns.
    public static let tacticWarning = 7

    public var isFollowUp: Bool
    public var vision: String
    public var pickedIdeas: [String] = []
    public private(set) var goals: [GoalChoice] = []

    public init(isFollowUp: Bool, vision: String) {
        self.isFollowUp = isFollowUp
        self.vision = vision
        // A prefilled vision (follow-up) keeps the ideas it was built from, in catalog order.
        pickedIdeas = OnboardingCatalog.visionIdeas.filter { vision.contains($0) }
    }

    public var pages: [Page] {
        (isFollowUp ? [] : [.welcome]) + [.vision, .goals] + goals.indices.map { .goal($0) } + [.plan]
    }

    public var countedTotal: Int { pages.filter { $0 != .welcome }.count }

    public func stepNumber(of page: Page) -> Int? {
        guard page != .welcome else { return nil }
        return pages.filter { $0 != .welcome }.firstIndex(of: page).map { $0 + 1 }
    }

    public func canContinue(from page: Page) -> Bool {
        switch page {
        case .welcome, .plan: true
        case .vision: !vision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .goals: (1...CycleLimits.goals).contains(goals.count)
        case .goal(let i): goals.indices.contains(i) && goals[i].tactics.contains(where: \.selected)
        }
    }

    public var selectedTacticCount: Int { goals.flatMap(\.tactics).filter(\.selected).count }

    public var tacticHint: String {
        let n = selectedTacticCount
        return "Insgesamt \(n) Taktiken · " + (n < Self.tacticWarning ? "gut machbar" : "viel für den Anfang – lieber weniger, dafür durchziehen")
    }

    // MARK: Editing

    public mutating func choose(_ suggestion: SuggestedGoal) throws {
        guard goals.count < CycleLimits.goals else { throw CycleError.tooManyGoals }
        let metrics = suggestion.metrics.map { MetricChoice(target: $0.target, unit: $0.unit) }
        let tactics = suggestion.tactics.enumerated().map { i, t in
            var choice = TacticChoice(title: t.title, schedule: t.schedule, selected: i < Self.preselectedTactics)
            choice.kind = t.kind
            choice.unit = t.unit
            return choice
        }
        goals.append(GoalChoice(title: suggestion.title, metrics: Array(metrics.prefix(1)),
                                tactics: Array(tactics.prefix(CycleLimits.onboardingTacticsPerGoal)), metricSuggestions: metrics))
    }

    public mutating func addCustomGoal(title: String) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CycleError.emptyTitle }
        try choose(SuggestedGoal(title: trimmed, metrics: [], tactics: []))
    }

    public mutating func removeGoal(at index: Int) {
        guard goals.indices.contains(index) else { return }
        goals.remove(at: index)
    }

    public mutating func setMetrics(_ metrics: [MetricChoice], goal: Int) throws {
        guard metrics.count <= CycleLimits.metricsPerGoal else { throw CycleError.tooManyMetrics }
        goals[goal].metrics = metrics
    }

    public mutating func toggleTactic(goal: Int, tactic: Int) throws {
        if !goals[goal].tactics[tactic].selected,
           goals[goal].tactics.filter(\.selected).count >= CycleLimits.onboardingTacticsPerGoal {
            throw CycleError.tooManyTactics
        }
        goals[goal].tactics[tactic].selected.toggle()
    }

    public mutating func setSchedule(_ schedule: Schedule, goal: Int, tactic: Int) {
        goals[goal].tactics[tactic].schedule = schedule
    }

    /// Adds a tactic, ticked when there is room.
    public mutating func addTactic(goal: Int, title: String) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CycleError.emptyTitle }
        let room = goals[goal].tactics.filter(\.selected).count < CycleLimits.onboardingTacticsPerGoal
        goals[goal].tactics.append(TacticChoice(title: trimmed, schedule: .daily, selected: room))
    }

    // MARK: Draft

    /// The cycle to create: start per `CycleStart` (or `start` for a follow-up), tracked from today.
    public func draft(today: DayKey, calendar: Calendar, start: DayKey? = nil) throws -> (draft: CycleDraft, trackingStart: DayKey) {
        var links: [MetricLink] = []
        let goalDrafts = goals.enumerated().map { gi, goal in
            let tactics = goal.tactics.filter(\.selected).map {
                TacticDraft(title: $0.title, kind: $0.kind, unit: $0.unit, valueMode: $0.valueMode, schedule: $0.schedule, target: nil)
            }
            let metrics: [Metric]
            if goal.metrics.isEmpty {
                metrics = [MetricDerivation.notCountable()]
            } else {
                metrics = goal.metrics.enumerated().map { mi, choice in
                    let (metric, link) = MetricDerivation.metric(title: choice.unit, target: choice.target, unit: choice.unit, tactics: tactics)
                    if let link { links.append(MetricLink(goal: gi, metric: mi, tactic: link)) }
                    return metric
                }
            }
            return GoalDraft(title: goal.title, metrics: metrics, tactics: tactics)
        }
        let draft = CycleDraft(start: start ?? CycleStart.start(for: today, calendar: calendar),
                               vision: vision.trimmingCharacters(in: .whitespacesAndNewlines), threeYearVision: "",
                               goals: goalDrafts, metricLinks: links)
        try draft.validate(enforceOnboardingLimits: true)
        return (draft, today)
    }
}
