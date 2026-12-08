import Foundation
import Observation
import ZieleAI
import ZieleCore

/// Lets exactly one of two racing tasks resume a continuation.
@MainActor
private final class OnceGate {
    private var done = false
    func claim() -> Bool {
        guard !done else { return false }
        done = true
        return true
    }
}

/// A goal suggestion on the „Ziele“ page; `fits` names the vision idea it matches (catalog only).
struct GoalSuggestion: Identifiable, Equatable {
    var id: String { goal.title }
    let goal: SuggestedGoal
    let fits: String?
}

/// Drives the guided onboarding (spec 2026-10-16 §5) on top of the core `OnboardingFlow`.
@Observable @MainActor
final class OnboardingModel {
    var flow: OnboardingFlow
    var page: OnboardingFlow.Page
    /// Follow-up cycle: fixed start (Monday after Woche 13); otherwise `CycleStart` from today.
    let fixedStart: DayKey?
    let threeYear: String
    var matching: [GoalSuggestion] = []
    var more: [GoalSuggestion] = []
    var isLoading = false
    var error: String?
    private var suggestionsFor: String?
    private let coach = CoachService()

    /// How long onboarding waits for the on-device KI before using the fixed list.
    static let aiTimeout: Duration = .seconds(8)

    init(isFollowUp: Bool, vision: String = "", threeYear: String = "", start: DayKey? = nil) {
        let flow = OnboardingFlow(isFollowUp: isFollowUp, vision: vision)
        self.flow = flow
        page = flow.pages[0]
        fixedStart = start
        self.threeYear = threeYear
    }

    var canContinue: Bool {
        guard flow.canContinue(from: page) else { return false }
        if case .goal(let i) = page {
            return flow.goals[i].metrics.allSatisfy { $0.target > 0 && !$0.unit.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        return true
    }

    func next() {
        guard canContinue, let i = flow.pages.firstIndex(of: page), i + 1 < flow.pages.count else { return }
        let target = flow.pages[i + 1]
        if target == .goals { Task { await loadSuggestions() } }
        page = target
    }

    func back() {
        guard let i = flow.pages.firstIndex(of: page), i > 0 else { return }
        page = flow.pages[i - 1]
    }

    // MARK: Vision ideas

    func toggleIdea(_ idea: String) {
        if let i = flow.pickedIdeas.firstIndex(of: idea) {
            flow.pickedIdeas.remove(at: i)
            flow.vision = flow.vision.replacingOccurrences(of: idea + ".", with: "")
                .replacingOccurrences(of: "  ", with: " ")
                .trimmingCharacters(in: .whitespaces)
        } else {
            flow.pickedIdeas.append(idea)
            let current = flow.vision.trimmingCharacters(in: .whitespacesAndNewlines)
            let separator = current.isEmpty ? "" : (current.hasSuffix(".") ? " " : ". ")
            flow.vision = current + separator + idea + "."
        }
    }

    // MARK: Suggestions

    /// KI first (prompt v2), the fixed catalog when it is unavailable, slow or fails.
    private func loadSuggestions() async {
        let vision = flow.vision
        guard suggestionsFor != vision else { return }
        suggestionsFor = vision
        let picked = flow.pickedIdeas
        let catalog = OnboardingCatalog.suggestions(picked: picked)
        let catalogMatching = catalog.matching.map { GoalSuggestion(goal: $0.goal, fits: $0.tags.first(where: picked.contains)) }
        matching = catalogMatching
        more = catalog.more.map { GoalSuggestion(goal: $0.goal, fits: nil) }
        guard CoachService.isAvailable else { return }
        isLoading = true
        let ai = await aiSuggestions(vision: vision)
        // The vision changed while the KI was busy: a newer load owns the list and the spinner.
        guard suggestionsFor == vision else { return }
        isLoading = false
        if let ai, !ai.isEmpty {
            matching = ai.map { GoalSuggestion(goal: $0, fits: nil) }
            more = Array((catalogMatching + more).filter { s in !ai.contains { $0.title == s.goal.title } }.prefix(3))
        }
    }

    /// The KI result, or nil when it fails or takes longer than `aiTimeout` – whichever comes first.
    private func aiSuggestions(vision: String) async -> [SuggestedGoal]? {
        let coach = coach
        let gate = OnceGate()
        return await withCheckedContinuation { (continuation: CheckedContinuation<[SuggestedGoal]?, Never>) in
            Task { @MainActor in
                let result = try? await coach.suggestions(vision: vision)
                if gate.claim() { continuation.resume(returning: result) }
            }
            Task { @MainActor in
                try? await Task.sleep(for: Self.aiTimeout)
                if gate.claim() { continuation.resume(returning: nil) }
            }
        }
    }

    func isChosen(_ suggestion: GoalSuggestion) -> Bool { flow.goals.contains { $0.title == suggestion.goal.title } }

    func choose(_ suggestion: GoalSuggestion) {
        attempt { try flow.choose(suggestion.goal) }
    }

    func addCustomGoal(_ title: String) {
        attempt { try flow.addCustomGoal(title: title) }
    }

    func removeGoal(at index: Int) {
        flow.removeGoal(at: index)
    }

    func toggleTactic(goal: Int, tactic: Int) {
        attempt { try flow.toggleTactic(goal: goal, tactic: tactic) }
    }

    func addTactic(goal: Int, title: String) {
        attempt { try flow.addTactic(goal: goal, title: title) }
    }

    /// täglich → 5× → 3× → 2× → 1× / Woche → täglich
    func cycleRhythm(goal: Int, tactic: Int) {
        let order: [Schedule] = [.daily, .perWeek(5), .perWeek(3), .perWeek(2), .perWeek(1)]
        let current = flow.goals[goal].tactics[tactic].schedule
        let i = order.firstIndex(of: current) ?? -1
        flow.setSchedule(order[(i + 1) % order.count], goal: goal, tactic: tactic)
    }

    func addMetric(_ metric: OnboardingFlow.MetricChoice, goal: Int) {
        attempt { try flow.setMetrics(flow.goals[goal].metrics + [metric], goal: goal) }
    }

    func removeMetric(at index: Int, goal: Int) {
        var metrics = flow.goals[goal].metrics
        metrics.remove(at: index)
        attempt { try flow.setMetrics(metrics, goal: goal) }
    }

    func updateMetric(_ metric: OnboardingFlow.MetricChoice, at index: Int, goal: Int) {
        var metrics = flow.goals[goal].metrics
        guard metrics.indices.contains(index) else { return }
        metrics[index] = metric
        attempt { try flow.setMetrics(metrics, goal: goal) }
    }

    func setNotCountable(goal: Int) {
        attempt { try flow.setMetrics([], goal: goal) }
    }

    // MARK: Finish

    func start(today: DayKey, calendar: Calendar) -> DayKey {
        fixedStart ?? CycleStart.start(for: today, calendar: calendar)
    }

    func finish(cycles: CycleStore) -> Bool {
        do {
            var (draft, tracking) = try flow.draft(today: cycles.today, calendar: cycles.calendar, start: fixedStart)
            draft.threeYearVision = threeYear
            try cycles.createCycle(draft, trackingStart: tracking)
            return true
        } catch {
            self.error = (error as? CycleError)?.message ?? error.localizedDescription
            return false
        }
    }

    private func attempt(_ change: () throws -> Void) {
        do { try change() } catch { self.error = (error as? CycleError)?.message ?? error.localizedDescription }
    }
}
