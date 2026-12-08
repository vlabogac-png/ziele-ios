import Foundation
import Testing
@testable import ZieleCore

@Suite struct OnboardingCatalogTests {
    @Test func twelveVisionIdeas() {
        #expect(OnboardingCatalog.visionIdeas.count == 12)
        #expect(OnboardingCatalog.visionIdeas.contains("Tue, was ich liebe"))
        #expect(OnboardingCatalog.visionIdeas.contains("Arbeite 4 Stunden am Tag"))
    }

    @Test func everyIdeaHasAGoal() {
        for idea in OnboardingCatalog.visionIdeas {
            #expect(!OnboardingCatalog.suggestions(picked: [idea]).matching.isEmpty, "\(idea)")
        }
    }

    @Test func suggestionsFollowVision() {
        let titles = OnboardingCatalog.suggestions(picked: ["Finanziell frei"]).matching.map(\.goal.title)
        #expect(titles.contains("Nebenbusiness starten"))
        #expect(titles.contains("3 Monatsgehälter Rücklage"))
        #expect(!titles.contains("Ruhiger Kopf"))
    }

    @Test func suggestionsWithoutPickedIdeas() {
        let result = OnboardingCatalog.suggestions(picked: [])
        #expect(result.matching.isEmpty)
        #expect(result.more.count == 3)
    }

    @Test func postsCountLinked() {
        let (metric, link) = MetricDerivation.metric(title: "Posts", target: 60, unit: "Posts", tactics: [checkTactic("1 Post")])
        #expect(metric.source == .count)
        #expect(link == 0)
        #expect(metric.direction == .atLeast)
        #expect(metric.start == nil)
        #expect(metric.target == 60)
    }

    @Test func kgWithoutValueTacticIsManual() {
        let (metric, link) = MetricDerivation.metric(title: "Gewicht", target: 75, unit: "kg", tactics: [checkTactic("Krafttraining")])
        #expect(metric.source == .manual)
        #expect(link == nil)
    }

    @Test func kgWithValueTacticLinks() {
        let tactics = [checkTactic("Gym"), valueTactic("Gewicht eintragen", unit: "kg", mode: .replace, target: nil)]
        let (metric, link) = MetricDerivation.metric(title: "Gewicht", target: 75, unit: "kg", tactics: tactics)
        #expect(metric.source == .latestValue)
        #expect(link == 1)
    }

    @Test func waistIsAtMost() {
        #expect(MetricDerivation.metric(title: "Taille", target: 85, unit: "cm Taille", tactics: []).0.direction == .atMost)
    }

    /// A bare body weight („75 kg“) can mean losing or gaining; derived as „mindestens“ with an empty
    /// start it would count as reached for anyone heavier. Catalog targets must read one way only.
    @Test func catalogHasNoAmbiguousWeightTarget() {
        let units = OnboardingCatalog.entries.flatMap(\.goal.metrics).map(\.unit)
        #expect(!units.contains("kg"))
    }

    @Test func notCountableMetric() {
        let m = MetricDerivation.notCountable()
        #expect(m.title == "Ø Erfüllung")
        #expect(m.unit == "%")
        #expect(m.target == 80)
        #expect(m.direction == .atLeast)
        #expect(m.source == .goalAverage)
    }
}
