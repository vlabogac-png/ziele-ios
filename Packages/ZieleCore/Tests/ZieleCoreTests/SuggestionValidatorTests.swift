import Testing
@testable import ZieleCore

private func metric(_ title: String = "Posts", unit: String = "Posts", start: Double = 0, target: Double = 84) -> SuggestedMetric {
    SuggestedMetric(title: title, unit: unit, start: start, target: target, direction: .atLeast)
}
private func tactic(_ title: String, _ schedule: Schedule = .daily) -> SuggestedTactic {
    SuggestedTactic(title: title, schedule: schedule, kind: .check, unit: "", target: nil)
}
private func goal(_ title: String, metrics: [SuggestedMetric] = [metric()], tactics: [SuggestedTactic]? = nil) -> SuggestedGoal {
    SuggestedGoal(title: title, metrics: metrics, tactics: tactics ?? [tactic("1 Post täglich")])
}

@Test func capsGoalsAndTactics() {
    let many = (1...5).map { g in goal("Ziel \(g)", tactics: (1...7).map { tactic("Taktik \(g).\($0)") }) }
    let out = SuggestionValidator.goals(many)
    #expect(out.count == 3)
    #expect(out.allSatisfy { $0.tactics.count == CycleLimits.onboardingTacticsPerGoal })
}

@Test func dropsInvalidMetrics() {
    let out = SuggestionValidator.goals([goal("A", metrics: [
        metric("Flach", start: 5, target: 5),
        metric("Negativ", start: -1, target: 10),
        metric("Ohne Einheit", unit: " "),
        metric("Gut"),
    ])])
    #expect(out.first?.metrics.map(\.title) == ["Gut"])
}

@Test func dropsExtremeWeightGoal() {
    let extreme = SuggestionValidator.goals([goal("Körper", metrics: [metric("Gewicht", unit: "kg", start: 73, target: 90)])])
    #expect(extreme.isEmpty)
    let fine = SuggestionValidator.goals([goal("Körper", metrics: [metric("Gewicht", unit: "kg", start: 73.5, target: 76)])])
    #expect(fine.first?.metrics.count == 1)
}

@Test func dedupesByTitle() {
    let out = SuggestionValidator.goals([
        goal("Lesen", tactics: [tactic("20 Seiten lesen"), tactic("20 seiten Lesen ")]),
        goal(" lesen"),
    ])
    #expect(out.count == 1)
    #expect(out.first?.tactics.count == 1)
}

@Test func dropsEmptyGoals() {
    let out = SuggestionValidator.goals([
        goal("Ohne Taktik", tactics: [tactic("  ")]),
        goal("Ohne Kennzahl", metrics: [metric(start: 1, target: 1)]),
        goal("  "),
        goal("Bad rhythm", tactics: [tactic("x", .perWeek(9))]),
    ])
    #expect(out.isEmpty)
}

@Test func questionsKeep3to5WithOptions() {
    let q = (1...7).map { CoachQuestion(text: "Frage \($0)?", options: ["Ja", "Nein", "ja", " "]) }
    let out = SuggestionValidator.questions(q)
    #expect(out.count == 5)
    #expect(out.allSatisfy { $0.options == ["Ja", "Nein"] })
    let few = SuggestionValidator.questions([CoachQuestion(text: "A?", options: ["x", "y"]),
                                            CoachQuestion(text: "B?", options: ["x"])])
    #expect(few.isEmpty)   // fewer than 3 usable questions → skip the step
}

@Test func suggestionListKeepsUpToSix() {
    let many = (1...8).map { goal("Ziel \($0)") }
    #expect(SuggestionValidator.goals(many, maxGoals: 6).count == 6)
    #expect(SuggestionValidator.goals(many).count == 3)
}
