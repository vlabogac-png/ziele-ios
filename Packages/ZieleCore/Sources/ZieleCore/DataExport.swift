import Foundation

/// JSON backup of all data until iCloud sync exists.
public enum DataExport {
    public static let schemaVersion = 3

    public static func json(plans: [DayPlan], reflections: [DayReflection], cycles: [Cycle], goals: [Goal],
                            tactics: [Tactic], logs: [TacticLog], weekPlans: [WeekPlan] = [], exportedAt: Date) throws -> Data {
        let plansByDay = Dictionary(plans.map { ($0.dateKey, $0) }, uniquingKeysWith: { a, _ in a })
        let reflectionsByDay = Dictionary(reflections.map { ($0.dateKey, $0) }, uniquingKeysWith: { a, _ in a })
        let keys = Set(plansByDay.keys).union(reflectionsByDay.keys).sorted()

        let days = keys.map { key in
            let plan = plansByDay[key]
            return ExportDay(
                date: key,
                main: plan?.main,
                secondary: plan?.secondary ?? [],
                todos: plan?.todos ?? [],
                startedAt: plan?.startedAt,
                reflection: reflectionsByDay[key].map {
                    ExportReflection(good: $0.good, grateful: $0.grateful, improve: $0.improve,
                                     noteForTomorrow: $0.noteForTomorrow, closedAt: $0.closedAt)
                })
        }

        let logsByTactic = Dictionary(grouping: logs, by: \.tacticUID)
        let exportCycles = cycles.sorted { $0.number < $1.number }.map { cycle in
            ExportCycle(
                number: cycle.number, start: cycle.startKey, vision: cycle.vision, threeYearVision: cycle.threeYearVision,
                review: ExportCycleReview(good: cycle.reviewGood, blocked: cycle.reviewBlocked,
                                          takeaway: cycle.reviewTakeaway, reviewedAt: cycle.reviewedAt),
                weeks: weekPlans.filter { $0.cycleUID == cycle.uid }.sorted { $0.week < $1.week }.map {
                    ExportWeek(week: $0.week, mainGoals: $0.mainGoals, extraGoals: $0.extraGoals, startedAt: $0.startedAt,
                               good: $0.good, improve: $0.improve, reviewedAt: $0.reviewedAt)
                },
                goals: goals.filter { $0.cycleUID == cycle.uid }.sorted { $0.order < $1.order }.map { goal in
                    ExportGoal(
                        order: goal.order, title: goal.title, metrics: goal.metrics,
                        tactics: tactics.filter { $0.goalUID == goal.uid }.sorted { $0.createdAt < $1.createdAt }.map { t in
                            ExportTactic(
                                id: t.uid, title: t.title, kind: t.kind, unit: t.unit, valueMode: t.valueMode,
                                periods: t.periods, endedKey: t.endedKey,
                                logs: (logsByTactic[t.uid] ?? []).sorted { $0.dateKey < $1.dateKey }
                                    .map { ExportLog(date: $0.dateKey, done: $0.done, value: $0.value) })
                        })
                })
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(ExportRoot(schemaVersion: schemaVersion, exportedAt: exportedAt,
                                             days: days, cycles: exportCycles))
    }
}

private struct ExportRoot: Encodable {
    let schemaVersion: Int
    let exportedAt: Date
    let days: [ExportDay]
    let cycles: [ExportCycle]
}

private struct ExportDay: Encodable {
    let date: String
    let main: PlanItem?
    let secondary: [PlanItem]
    let todos: [PlanItem]
    let startedAt: Date?
    let reflection: ExportReflection?

    // Explicit nulls so every day has the same keys.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(date, forKey: .date)
        try c.encode(main, forKey: .main)
        try c.encode(secondary, forKey: .secondary)
        try c.encode(todos, forKey: .todos)
        try c.encode(startedAt, forKey: .startedAt)
        try c.encode(reflection, forKey: .reflection)
    }

    enum CodingKeys: String, CodingKey { case date, main, secondary, todos, startedAt, reflection }
}

private struct ExportReflection: Encodable {
    let good: String
    let grateful: String
    let improve: String
    let noteForTomorrow: String
    let closedAt: Date?
}

private struct ExportCycle: Encodable {
    let number: Int
    let start: String
    let vision: String
    let threeYearVision: String
    let review: ExportCycleReview
    let weeks: [ExportWeek]
    let goals: [ExportGoal]
}

private struct ExportCycleReview: Encodable {
    let good: String
    let blocked: String
    let takeaway: String
    let reviewedAt: Date?
}

private struct ExportWeek: Encodable {
    let week: Int
    let mainGoals: [PlanItem]
    let extraGoals: [PlanItem]
    let startedAt: Date?
    let good: String
    let improve: String
    let reviewedAt: Date?
}

private struct ExportGoal: Encodable {
    let order: Int
    let title: String
    let metrics: [Metric]
    let tactics: [ExportTactic]
}

private struct ExportTactic: Encodable {
    let id: UUID
    let title: String
    let kind: TacticKind
    let unit: String
    let valueMode: ValueMode
    let periods: [TacticPeriod]
    let endedKey: String?
    let logs: [ExportLog]
}

private struct ExportLog: Encodable {
    let date: String
    let done: Bool
    let value: Double?
}
