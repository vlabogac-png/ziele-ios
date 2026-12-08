import Foundation
import ZieleCore
#if canImport(FoundationModels)
import FoundationModels
#endif

public enum CoachError: Error, Equatable {
    case unavailable, failed, timedOut
}

/// On-device suggestions for onboarding. Never creates data; callers show the result for confirmation.
@MainActor
public final class CoachService {
    public init() {}

    /// True on iOS/macOS 26+ with Apple Intelligence ready for this language.
    nonisolated public static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    /// Prompt v2: 3–6 goals with metrics and tactics for the onboarding, validated.
    public func suggestions(vision: String) async throws -> [SuggestedGoal] {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *), Self.isAvailable {
            let result = try await withTimeout {
                let session = LanguageModelSession(instructions: Prompts.instructions)
                return try await session.respond(to: Prompts.suggestions(vision: vision), generating: GenSuggestions.self,
                                                 options: GenerationOptions(sampling: .greedy)).content
            }
            return SuggestionValidator.goals(result.goals.map(\.goal.suggestion), maxGoals: 6)
        }
        #endif
        throw CoachError.unavailable
    }

    /// 20 s, then give up so onboarding never blocks.
    private func withTimeout<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await work() }
            group.addTask {
                try await Task.sleep(for: .seconds(20))
                throw CoachError.timedOut
            }
            defer { group.cancelAll() }
            do {
                guard let first = try await group.next() else { throw CoachError.failed }
                return first
            } catch let error as CoachError {
                throw error
            } catch {
                throw CoachError.failed
            }
        }
    }
}
