import Foundation

/// Example Zyklus 1 with ten tracked days (5.–14.10.2026).
/// Offered only in DEBUG builds.
@MainActor
public enum DeveloperSeed {
    public static func applyZyklus1(cycles: CycleStore) throws -> Cycle {
        guard try cycles.currentCycle() == nil else { throw CycleError.alreadySeeded }

        let posts = Metric(title: "Posts", unit: "", start: 0, target: 90, direction: .atLeast, source: .count)
        let weight = Metric(title: "Gewicht", unit: "kg", start: 76.5, target: 79, direction: .atLeast, source: .latestValue)
        let waist = Metric(title: "Taille", unit: "cm", start: 84, target: 87, direction: .atMost, source: .latestValue)
        let pullups = Metric(title: "Klimmzüge", unit: "Wdh.", start: nil, target: 12, direction: .atLeast, source: .latestValue)
        let habits = Metric(title: "Ø Erfüllung", unit: "%", start: 0, target: 80, direction: .atLeast, source: .goalAverage)

        func check(_ title: String, _ schedule: Schedule = .daily) -> TacticDraft {
            TacticDraft(title: title, kind: .check, unit: "", valueMode: .replace, schedule: schedule, target: nil)
        }
        func value(_ title: String, _ unit: String, _ mode: ValueMode, _ target: Double?, _ schedule: Schedule = .daily) -> TacticDraft {
            TacticDraft(title: title, kind: .value, unit: unit, valueMode: mode, schedule: schedule, target: target)
        }

        let draft = CycleDraft(
            start: DayKey("2026-10-05")!,
            vision: "Die beste Version von mir: diszipliniert, fokussiert, sportlich, ausgeglichen. Ein Skill: Content Creation.",
            threeYearVision: "",
            goals: [
                GoalDraft(title: "90 Posts", metrics: [posts], tactics: [check("1 Post")]),
                GoalDraft(title: "Körper", metrics: [weight, waist, pullups], tactics: [
                    value("Morgens wiegen", "kg", .replace, nil),
                    value("Taille messen", "cm", .replace, nil),
                    value("Klimmzüge", "Wdh.", .replace, nil, .perWeek(3)),
                    check("Gym", .perWeek(5)),
                    value("Protein", "g", .sum, 140),
                    value("kcal", "kcal", .sum, 2900),
                ]),
                GoalDraft(title: "Gewohnheiten an 80 % der Tage", metrics: [habits],
                          tactics: [check("Meditation"), check("Kalte Dusche")]),
            ],
            metricLinks: [
                MetricLink(goal: 0, metric: 0, tactic: 0),
                MetricLink(goal: 1, metric: 0, tactic: 0),
                MetricLink(goal: 1, metric: 1, tactic: 1),
                MetricLink(goal: 1, metric: 2, tactic: 2),
            ])
        let cycle = try cycles.createCycle(draft, trackingStart: draft.start, enforceOnboardingLimits: false)

        let tactics = Dictionary(uniqueKeysWithValues: try cycles.allTactics(of: cycle).map { ($0.title, $0) })
        // No tracking yet: start on the day of seeding.
        for title in ["Klimmzüge", "Kalte Dusche"] {
            tactics[title]?.periods[0].fromKey = cycles.today.rawValue
        }

        for (offset, row) in tracking.enumerated() {
            let day = DayKey("2026-10-05")!.adding(days: offset, calendar: cycles.calendar)
            if row.post { try cycles.writeLog(tactics["1 Post"]!, day: day, done: true, value: nil) }
            if row.gym { try cycles.writeLog(tactics["Gym"]!, day: day, done: true, value: nil) }
            if row.meditation { try cycles.writeLog(tactics["Meditation"]!, day: day, done: true, value: nil) }
            try cycles.writeLog(tactics["Morgens wiegen"]!, day: day, done: false, value: row.weight)
            try cycles.writeLog(tactics["Taille messen"]!, day: day, done: false, value: row.waist)
            if let kcal = row.kcal { try cycles.writeLog(tactics["kcal"]!, day: day, done: false, value: kcal) }
            if let protein = row.protein { try cycles.writeLog(tactics["Protein"]!, day: day, done: false, value: protein) }
        }
        try cycles.context.save()
        return cycle
    }

    private struct Row {
        let post: Bool, weight: Double, waist: Double, kcal: Double?, protein: Double?, gym: Bool, meditation: Bool
    }

    /// 5.10. … 14.10.2026, example values.
    private static let tracking: [Row] = [
        Row(post: true, weight: 76.5, waist: 84, kcal: 3100, protein: 163, gym: true, meditation: true),
        Row(post: true, weight: 76.7, waist: 84, kcal: 2988, protein: 209, gym: true, meditation: true),
        Row(post: true, weight: 76.6, waist: 86, kcal: 3177, protein: 158, gym: true, meditation: false),
        Row(post: true, weight: 77.3, waist: 85, kcal: 2256, protein: 119, gym: true, meditation: false),
        Row(post: true, weight: 77.0, waist: 84, kcal: 3042, protein: 159, gym: true, meditation: false),
        Row(post: true, weight: 77.5, waist: 83, kcal: 2830, protein: 157, gym: true, meditation: false),
        Row(post: true, weight: 78.2, waist: 86, kcal: 3000, protein: 156, gym: false, meditation: true),
        Row(post: true, weight: 77.7, waist: 84, kcal: 2935, protein: 157, gym: true, meditation: false),
        Row(post: true, weight: 78.1, waist: 83, kcal: 3111, protein: 182, gym: true, meditation: true),
        Row(post: false, weight: 78.0, waist: 85, kcal: nil, protein: nil, gym: false, meditation: false),
    ]
}
