import Foundation

public enum ShareCell: Equatable, Sendable { case done, open, future, inactive }

public struct ShareTacticRow: Equatable, Sendable {
    public var title: String
    /// Seven cells, first day of the cycle week first.
    public var cells: [ShareCell]
    public var percent: Int?
}

public struct ShareMetric: Equatable, Sendable {
    public var title: String
    public var current: Double?
    public var target: Double
    public var unit: String
    public var met: Bool

    public init(title: String, current: Double?, target: Double, unit: String, met: Bool) {
        self.title = title
        self.current = current
        self.target = target
        self.unit = unit
        self.met = met
    }
}

public struct ShareGoal: Equatable, Sendable {
    public var title: String
    public var metrics: [ShareMetric]

    public init(title: String, metrics: [ShareMetric]) {
        self.title = title
        self.metrics = metrics
    }
}

public struct ShareWeekGoal: Equatable, Sendable {
    public var text: String
    public var done: Bool
    public var main: Bool

    public init(text: String, done: Bool, main: Bool) {
        self.text = text
        self.done = done
        self.main = main
    }
}

/// Everything the 9:16 share card shows for one cycle week.
public struct ShareCard: Equatable, Sendable {
    public var cycleNumber: Int
    public var week: Int
    public var score: Int?
    /// Score ≥ 85 %.
    public var won: Bool
    /// The week is still running; the score counts up to today.
    public var running: Bool
    /// "12.–18.10.2026", across months or years "28.12.2026–03.01.2027".
    public var period: String
    /// Cycle day of today (running week) or of the week's last day.
    public var dayIndex: Int
    /// Days before Woche 13: 84, or 14 for a test cycle.
    public var cycleDays: Int
    /// Hauptziele first, then weitere Ziele; empty unless the week plan was started.
    public var weekGoals: [ShareWeekGoal]
    public var goals: [ShareGoal]
    public var tactics: [ShareTacticRow]
    public var hiddenTactics: Int
    /// "" or "@name".
    public var handle: String

    /// The same card showing at most `count` tactics; the rest count towards „+ n weitere“.
    public func limitingTactics(to count: Int) -> ShareCard {
        guard tactics.count > count else { return self }
        var card = self
        card.hiddenTactics += tactics.count - count
        card.tactics = Array(tactics.prefix(count))
        return card
    }
}

@MainActor
public enum ShareCardBuilder {
    public static func card(cycle: Cycle, week: Int, cycles: CycleStore, handle: String, maxTactics: Int = 10) throws -> ShareCard {
        let calendar = cycles.calendar(for: cycle)
        let window = calendar.window(week: week)
        let today = cycles.today
        let running = window.contains(today)
        let scores = try cycles.weekScores(cycle: cycle, week: week)

        var weekGoals: [ShareWeekGoal] = []
        if let plan = try cycles.weekPlan(cycle, week: week), plan.startedAt != nil {
            weekGoals = plan.mainGoals.map { ShareWeekGoal(text: $0.text, done: $0.done, main: true) }
                + plan.extraGoals.map { ShareWeekGoal(text: $0.text, done: $0.done, main: false) }
        }

        let goals = try cycles.goals(of: cycle).map { goal in
            ShareGoal(title: goal.title, metrics: try goal.metrics.map { metric in
                let status = try cycles.status(of: metric, in: goal, cycle: cycle)
                return ShareMetric(title: metric.title, current: status.current, target: metric.target,
                                   unit: metric.unit, met: status.met)
            })
        }

        let rows = try cycles.allTactics(of: cycle, includeEnded: true)
            .filter { t in window.days.contains { cycles.isActive(t, on: $0) } }
            .map { t in
                ShareTacticRow(title: t.title, cells: try window.days.map { day in
                    guard cycles.isActive(t, on: day) else { return .inactive }
                    if try cycles.isDone(t, on: day) { return .done }
                    return day > today ? .future : .open
                }, percent: scores.perTactic[t.uid]?.percent)
            }

        let score = scores.total.percent
        return ShareCard(
            cycleNumber: cycle.number, week: week, score: score, won: (score ?? 0) >= 85, running: running,
            period: period(window),
            dayIndex: calendar.dayIndex(running ? today : window.days.last!), cycleDays: calendar.days,
            weekGoals: weekGoals, goals: goals,
            tactics: Array(rows.prefix(maxTactics)), hiddenTactics: max(rows.count - maxTactics, 0),
            handle: formatHandle(handle))
    }

    public static func formatHandle(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return trimmed.hasPrefix("@") ? trimmed : "@\(trimmed)"
    }

    public static func period(_ window: WeekWindow) -> String {
        let first = window.days.first!, last = window.days.last!
        if first.year == last.year { return "\(window.label)\(last.year)" }
        return "\(first.full)–\(last.full)"
    }
}
