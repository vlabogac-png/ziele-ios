import Foundation

/// Fixed onboarding suggestions: vision ideas and goals linked to them. Used when the on-device
/// AI is unavailable or fails. Content mirrors `design/prototypes/onboarding.html`.
public enum OnboardingCatalog {
    public static let visionIdeas = [
        "Fit und voller Energie", "Ruhig und fokussiert", "Tue, was ich liebe", "Arbeite 4 Stunden am Tag",
        "Finanziell frei", "Mein eigenes Business", "Mehr Zeit für Familie", "Gesund und schmerzfrei",
        "Content Creator mit Reichweite", "Reise, wann ich will", "Lerne ständig Neues", "Starke Beziehungen",
    ]

    public struct Entry: Equatable, Sendable {
        public var goal: SuggestedGoal
        /// Vision ideas this goal fits.
        public var tags: [String]
    }

    public static let entries: [Entry] = [
        entry("Sportlicher Körper", ["Fit und voller Energie", "Gesund und schmerzfrei"],
              metrics: [(10, "Klimmzüge"), (5, "kg abgenommen"), (85, "cm Taille")],
              tactics: [("Krafttraining", .perWeek(3)), ("10.000 Schritte", .daily),
                        ("Protein zu jeder Mahlzeit", .daily), ("Kein Zucker nach 18 Uhr", .daily)]),
        entry("Mehr Energie im Alltag", ["Fit und voller Energie"],
              metrics: [(7, "Std. Schlaf im Schnitt")],
              tactics: [("Vor 23 Uhr ins Bett", .daily), ("Kein Handy nach 22 Uhr", .daily), ("Morgens 10 Min. raus", .daily)]),
        entry("Ruhiger Kopf", ["Ruhig und fokussiert"], metrics: [],
              tactics: [("10 Min. meditieren", .daily), ("Abends Tagebuch", .perWeek(3)), ("Ein Tag ohne Social Media", .perWeek(1))]),
        entry("Deep Work statt Ablenkung", ["Ruhig und fokussiert", "Arbeite 4 Stunden am Tag"],
              metrics: [(4, "Std. Fokuszeit pro Tag")],
              tactics: [("Fokusblock ohne Handy", .daily), ("Wochenplan am Sonntag", .perWeek(1))]),
        entry("Nebenbusiness starten", ["Mein eigenes Business", "Tue, was ich liebe", "Finanziell frei"],
              metrics: [(3, "zahlende Kunden"), (1000, "€ Umsatz")],
              tactics: [("2 Std. am Business", .perWeek(3)), ("5 Leute ansprechen", .perWeek(1))]),
        entry("3 Monatsgehälter Rücklage", ["Finanziell frei"], metrics: [(3000, "€ gespart")],
              tactics: [("Ausgaben eintragen", .daily), ("Sparplan prüfen", .perWeek(1))]),
        entry("Abends wirklich frei", ["Mehr Zeit für Familie", "Arbeite 4 Stunden am Tag"],
              metrics: [(5, "Abende ohne Arbeit pro Woche")],
              tactics: [("Laptop um 18 Uhr zu", .daily), ("Familienabend planen", .perWeek(1))]),
        entry("1.000 Follower", ["Content Creator mit Reichweite"], metrics: [(1000, "Follower"), (60, "Posts")],
              tactics: [("1 Post", .daily), ("Ideen sammeln", .perWeek(2))]),
        entry("Ein Buch pro Monat", ["Lerne ständig Neues"], metrics: [(3, "Bücher")],
              tactics: [("20 Seiten lesen", .daily)]),
        entry("Erste Reise allein planen", ["Reise, wann ich will"], metrics: [(1, "gebuchte Reise")],
              tactics: [("30 Min. Reiseplanung", .perWeek(1))]),
        entry("Rücken ohne Schmerzen", ["Gesund und schmerzfrei"], metrics: [],
              tactics: [("Mobility 10 Min.", .daily), ("Physio-Übungen", .perWeek(3))]),
        entry("Wöchentliches Date", ["Starke Beziehungen", "Mehr Zeit für Familie"], metrics: [(10, "Dates")],
              tactics: [("Date planen", .perWeek(1))]),
    ]

    /// Entries matching any picked idea (catalog order), and up to 3 others.
    public static func suggestions(picked: [String]) -> (matching: [Entry], more: [Entry]) {
        let matching = entries.filter { $0.tags.contains(where: picked.contains) }
        let more = entries.filter { !$0.tags.contains(where: picked.contains) }.prefix(3)
        return (matching, Array(more))
    }

    private static func entry(_ title: String, _ tags: [String], metrics: [(Double, String)],
                              tactics: [(String, Schedule)]) -> Entry {
        Entry(goal: SuggestedGoal(
            title: title,
            metrics: metrics.map { SuggestedMetric(title: $0.1, unit: $0.1, start: 0, target: $0.0, direction: .atLeast) },
            tactics: tactics.map { SuggestedTactic(title: $0.0, schedule: $0.1, kind: .check, unit: "", target: nil) }),
              tags: tags)
    }
}

/// Turns an onboarding target („Am Ende: 60 Posts“) into a metric without asking for source,
/// direction or start (spec §6, §10.1).
public enum MetricDerivation {
    private static let atMostWords = ["taille", "umfang", "ausgaben", "bildschirmzeit", "kcal"]

    public static func metric(title: String, target: Double, unit: String, tactics: [TacticDraft]) -> (Metric, linkedTactic: Int?) {
        let lowerUnit = unit.lowercased()
        let direction: MetricDirection = atMostWords.contains { lowerUnit.contains($0) || title.lowercased().contains($0) }
            ? .atMost : .atLeast
        func make(_ source: MetricSourceKind) -> Metric {
            Metric(title: title, unit: unit, start: nil, target: target, direction: direction, source: source)
        }
        // A measurement tactic with the same unit (Gewicht eintragen, kg) feeds the metric.
        if let i = tactics.firstIndex(where: { $0.kind == .value && $0.valueMode == .replace && $0.unit.lowercased() == lowerUnit }) {
            return (make(.latestValue), i)
        }
        let stem = Self.stem(lowerUnit)
        if !stem.isEmpty, let i = tactics.firstIndex(where: { $0.kind == .check && $0.title.lowercased().contains(stem) }) {
            return (make(.count), i)
        }
        return (make(.manual), nil)
    }

    public static func notCountable() -> Metric {
        Metric(title: "Ø Erfüllung", unit: "%", start: nil, target: 80, direction: .atLeast, source: .goalAverage)
    }

    /// „Posts“ → „post“, „Bücher“ → „büch“: drop one plural ending.
    private static func stem(_ unit: String) -> String {
        guard unit.count > 3, let last = unit.last, "sen".contains(last) else { return unit }
        return String(unit.dropLast())
    }
}
