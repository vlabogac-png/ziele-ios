import Foundation
#if canImport(FoundationModels)
import FoundationModels
import ZieleCore

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GenSuggestions {
    @Guide(description: "3 bis 6 Zielvorschläge für 12 Wochen", .count(3...6))
    var goals: [GenSuggestedGoal]
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GenSuggestedGoal {
    @Guide(description: "Kurzer, allgemein verständlicher Titel, z. B. „Sportlicher Körper“")
    var title: String
    @Guide(description: "1 bis 3 messbare Kennzahlen", .count(1...3))
    var metrics: [GenMetric]
    @Guide(description: "2 bis 4 Taktiken (Handlungen)", .count(2...4))
    var tactics: [GenTactic]

    var goal: GenGoal { GenGoal(title: title, metrics: metrics, tactics: tactics) }
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GenGoal {
    @Guide(description: "Kurzer Titel des Ergebnisses, z. B. „90 Posts“")
    var title: String
    @Guide(description: "1 bis 3 messbare Kennzahlen", .count(1...3))
    var metrics: [GenMetric]
    @Guide(description: "1 bis 3 Taktiken (Handlungen)", .count(1...3))
    var tactics: [GenTactic]
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
enum GenDirection {
    case mindestens, hoechstens
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GenMetric {
    @Guide(description: "Name der Kennzahl, z. B. „Gewicht“")
    var title: String
    @Guide(description: "Einheit, z. B. „kg“, „Posts“, „Bücher“")
    var unit: String
    @Guide(description: "Wert heute")
    var start: Double
    @Guide(description: "Wert nach 12 Wochen")
    var target: Double
    var direction: GenDirection
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
enum GenRhythm {
    case taeglich, proWoche
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GenTactic {
    @Guide(description: "Konkrete Handlung, z. B. „20 Seiten lesen“")
    var title: String
    var rhythm: GenRhythm
    @Guide(description: "Wie oft pro Woche, nur bei proWoche", .range(1...6))
    var timesPerWeek: Int
    @Guide(description: "true, wenn täglich ein Wert eingetragen wird (z. B. Gramm Protein)")
    var measured: Bool
    @Guide(description: "Einheit des Werts, sonst leer")
    var unit: String
    @Guide(description: "Tagesziel des Werts, 0 wenn keins")
    var target: Double
}

@available(iOS 26.0, macOS 26.0, *)
extension GenGoal {
    var suggestion: SuggestedGoal {
        SuggestedGoal(
            title: title,
            metrics: metrics.map {
                SuggestedMetric(title: $0.title, unit: $0.unit, start: $0.start, target: $0.target,
                                direction: $0.direction == .hoechstens ? .atMost : .atLeast)
            },
            tactics: tactics.map {
                SuggestedTactic(title: $0.title,
                                schedule: $0.rhythm == .taeglich ? .daily : .perWeek($0.timesPerWeek),
                                kind: $0.measured ? .value : .check,
                                unit: $0.measured ? $0.unit : "",
                                target: $0.measured && $0.target > 0 ? $0.target : nil)
            })
    }
}
#endif
