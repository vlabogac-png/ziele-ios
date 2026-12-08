import Testing
import ZieleAI
import ZieleCore

/// Fixed visions the prompts must handle. Run where Apple Intelligence is available (Mac with macOS 26
/// and Apple Intelligence on, or a device); skipped elsewhere.
private let visions = [
    "Die beste Version von mir: diszipliniert, fokussiert, sportlich, ausgeglichen. Ein Skill: Content Creation.",
    "Ich will einen Marathon unter 4 Stunden laufen.",
    "Mein Online-Business soll 2000 € im Monat bringen.",
    "Ich will Spanisch auf B1 sprechen.",
    "Mehr Zeit mit meiner Familie, weniger Handy.",
    "Ich will ein Buch schreiben.",
]

@MainActor
@Suite(.enabled(if: CoachService.isAvailable), .serialized)
struct CoachEvalTests {
    let coach = CoachService()

    /// Prompt v2: suggestions for the guided onboarding.
    @Test(arguments: visions)
    func suggestionsAreChoosable(vision: String) async throws {
        let goals = try await coach.suggestions(vision: vision)
        #expect((3...6).contains(goals.count), "\(vision): \(goals.count) suggestions")
        for goal in goals {
            #expect(!goal.metrics.isEmpty && goal.metrics.allSatisfy { !$0.unit.isEmpty })
            #expect((2...4).contains(goal.tactics.count), "\(goal.title): \(goal.tactics.count) tactics")
        }
    }

    @Test func greedyIsStable() async throws {
        let first = try await coach.suggestions(vision: visions[1])
        let second = try await coach.suggestions(vision: visions[1])
        #expect(first.map(\.title) == second.map(\.title))
    }
}
