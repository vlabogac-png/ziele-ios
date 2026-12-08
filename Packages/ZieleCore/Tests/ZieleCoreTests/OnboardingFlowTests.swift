import Foundation
import Testing
@testable import ZieleCore

@Suite struct OnboardingFlowTests {
    private func entry(_ title: String) -> SuggestedGoal {
        OnboardingCatalog.entries.first { $0.goal.title == title }!.goal
    }

    private func flow(goals titles: [String]) throws -> OnboardingFlow {
        var f = OnboardingFlow(isFollowUp: false, vision: "Ich bin fit")
        for t in titles { try f.choose(entry(t)) }
        return f
    }

    @Test func pagesFollowGoalCount() throws {
        let three = try flow(goals: ["Sportlicher Körper", "Mehr Energie im Alltag", "Ruhiger Kopf"])
        #expect(three.pages == [.welcome, .vision, .goals, .goal(0), .goal(1), .goal(2), .plan])
        #expect(three.countedTotal == 6)
        #expect(three.stepNumber(of: .welcome) == nil)
        #expect(three.stepNumber(of: .vision) == 1)
        #expect(three.stepNumber(of: .plan) == 6)
        #expect(try flow(goals: ["Ruhiger Kopf"]).countedTotal == 4)
        var followUp = OnboardingFlow(isFollowUp: true, vision: "V")
        try followUp.choose(entry("Ruhiger Kopf"))
        #expect(followUp.pages.first == .vision)
    }

    /// Follow-up: the previous vision comes back, so do the ideas it was built from.
    @Test func prefilledVisionMarksItsIdeas() {
        let f = OnboardingFlow(isFollowUp: true, vision: "Fit und voller Energie. Mein eigenes Business. Und mehr.")
        #expect(f.pickedIdeas == ["Fit und voller Energie", "Mein eigenes Business"])
        #expect(OnboardingFlow(isFollowUp: false, vision: "").pickedIdeas.isEmpty)
    }

    @Test func noGoalPreselected() {
        let f = OnboardingFlow(isFollowUp: false, vision: "")
        #expect(f.goals.isEmpty)
        #expect(!f.canContinue(from: .goals))
    }

    @Test func visionRequired() {
        #expect(!OnboardingFlow(isFollowUp: false, vision: "   ").canContinue(from: .vision))
        #expect(OnboardingFlow(isFollowUp: false, vision: "Ich bin fit").canContinue(from: .vision))
    }

    @Test func choosePreselectsFirstMetricAndTwoTactics() throws {
        let f = try flow(goals: ["Sportlicher Körper"])
        #expect(f.goals[0].metrics == [OnboardingFlow.MetricChoice(target: 10, unit: "Klimmzüge")])
        #expect(f.goals[0].metricSuggestions.count == 3)
        #expect(f.goals[0].tactics.map(\.selected) == [true, true, false, false])
        #expect(try flow(goals: ["Ruhiger Kopf"]).goals[0].metrics.isEmpty)
    }

    @Test func goalPageNeedsTactic() throws {
        var f = try flow(goals: ["Ruhiger Kopf"])
        #expect(f.canContinue(from: .goal(0)))
        for i in f.goals[0].tactics.indices where f.goals[0].tactics[i].selected { try f.toggleTactic(goal: 0, tactic: i) }
        #expect(!f.canContinue(from: .goal(0)))
    }

    @Test func maxThreeGoals() throws {
        var f = try flow(goals: ["Sportlicher Körper", "Mehr Energie im Alltag", "Ruhiger Kopf"])
        #expect(throws: CycleError.tooManyGoals) { try f.choose(entry("Wöchentliches Date")) }
    }

    @Test func sixthTacticRejected() throws {
        var f = try flow(goals: ["Sportlicher Körper"])
        try f.addTactic(goal: 0, title: "Laufen")
        for i in f.goals[0].tactics.indices where !f.goals[0].tactics[i].selected { try f.toggleTactic(goal: 0, tactic: i) }
        #expect(f.goals[0].tactics.filter(\.selected).count == 5)
        try f.addTactic(goal: 0, title: "Schwimmen")
        #expect(throws: CycleError.tooManyTactics) { try f.toggleTactic(goal: 0, tactic: 5) }
    }

    @Test func tacticHintThresholds() throws {
        var f = try flow(goals: ["Sportlicher Körper", "Mehr Energie im Alltag", "Ruhiger Kopf"])
        #expect(f.selectedTacticCount == 6)
        #expect(f.tacticHint == "Insgesamt 6 Taktiken · gut machbar")
        try f.toggleTactic(goal: 0, tactic: 2)
        #expect(f.tacticHint == "Insgesamt 7 Taktiken · viel für den Anfang – lieber weniger, dafür durchziehen")
    }

    @Test func removeGoal() throws {
        var f = try flow(goals: ["Sportlicher Körper", "Ruhiger Kopf"])
        f.removeGoal(at: 0)
        #expect(f.goals.map(\.title) == ["Ruhiger Kopf"])
    }

    @Test func draftOnThursday() throws {
        var f = try flow(goals: ["1.000 Follower", "Ruhiger Kopf"])
        try f.setMetrics([OnboardingFlow.MetricChoice(target: 60, unit: "Posts")], goal: 0)
        let (draft, tracking) = try f.draft(today: day("2026-10-15"), calendar: berlin)
        #expect(draft.start == day("2026-10-19"))
        #expect(tracking == day("2026-10-15"))
        #expect(draft.vision == "Ich bin fit")
        #expect(draft.threeYearVision == "")
        #expect(draft.goals[0].tactics.map(\.title) == ["1 Post", "Ideen sammeln"])
        #expect(draft.goals[0].metrics[0].source == .count)
        #expect(draft.metricLinks == [MetricLink(goal: 0, metric: 0, tactic: 0)])
        #expect(draft.goals[1].metrics == [MetricDerivation.notCountable()].map { m in var x = m; x.id = draft.goals[1].metrics[0].id; return x })
        try draft.validate(enforceOnboardingLimits: true)
    }

    @Test func draftUsesGivenStartForFollowUp() throws {
        var f = OnboardingFlow(isFollowUp: true, vision: "V")
        try f.choose(entry("Ruhiger Kopf"))
        let (draft, tracking) = try f.draft(today: day("2026-12-30"), calendar: berlin, start: day("2027-01-04"))
        #expect(draft.start == day("2027-01-04"))
        #expect(tracking == day("2026-12-30"))
    }
}
