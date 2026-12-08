import Foundation

public struct TacticScore: Equatable, Sendable {
    public var planned: Double
    public var done: Double
    /// nil when nothing was planned
    public var percent: Int?

    public init(planned: Double, done: Double, percent: Int?) {
        self.planned = planned
        self.done = done
        self.percent = percent
    }

    static let empty = TacticScore(planned: 0, done: 0, percent: nil)

    static func of(planned: Double, done: Double) -> TacticScore {
        guard planned > 0 else { return TacticScore(planned: 0, done: done, percent: nil) }
        return TacticScore(planned: planned, done: done, percent: Int((min(done / planned, 1) * 100).rounded()))
    }
}

/// Execution score (12-Week-Year): done ÷ planned tactic units. ≥ 85 % wins the week.
public enum ScoreEngine {
    /// One tactic, one cycle week. Days without an active period don't count.
    /// In the running week a day counts only once it is over, or today if already done.
    public static func week(window: WeekWindow, today: DayKey, period: (DayKey) -> TacticPeriod?,
                            isDone: (DayKey) -> Bool, cycle: CycleCalendar) -> TacticScore {
        guard let weekNo = cycle.week(of: window.days[0]), weekNo <= cycle.weeks, window.days[0] <= today else { return .empty }
        let running = window.contains(today)
        let active = window.days.compactMap { day in period(day).map { (day, $0) } }
        guard !active.isEmpty else { return .empty }

        var planned = 0.0
        var done = 0.0

        // täglich
        for (day, p) in active where p.schedule.kind == .daily {
            let finished = day < today || !running
            let doneToday = isDone(day)
            if finished || doneToday {
                planned += 1
                if doneToday { done += 1 }
            }
        }

        // x-mal pro Woche, anteilig nach aktiven Tagen – jeder Zeitraum mit seinem eigenen x,
        // damit eine Änderung mitten in der Woche die Tage davor nicht umbewertet.
        let perWeek = active.filter { $0.1.schedule.kind == .perWeek }
        if !perWeek.isEmpty {
            let share = { (days: [(DayKey, TacticPeriod)]) in
                days.reduce(0.0) { $0 + Double($1.1.schedule.timesPerWeek) / 7 }
            }
            let fullPlanned = max(1, share(perWeek).rounded())
            let doneDays = Double(perWeek.filter { isDone($0.0) }.count)
            let doneCapped = min(doneDays, fullPlanned)
            if running {
                planned += max(share(perWeek.filter { $0.0 < today }), doneCapped)
            } else {
                planned += fullPlanned
            }
            done += doneCapped
        }

        // einmalig in der Fälligkeitswoche
        let once = active.filter { $0.1.schedule.kind == .once && $0.1.schedule.dueWeek == weekNo }
        if !once.isEmpty {
            let wasDone = once.contains { isDone($0.0) }
            if wasDone || !running {
                planned += 1
                if wasDone { done += 1 }
            }
        }

        return .of(planned: planned, done: done)
    }

    /// Σ done ÷ Σ planned.
    public static func total(_ scores: [TacticScore]) -> TacticScore {
        .of(planned: scores.reduce(0) { $0 + $1.planned }, done: scores.reduce(0) { $0 + $1.done })
    }

    /// One tactic over weeks 1 … current.
    public static func cycleTactic(cycle: CycleCalendar, today: DayKey, period: (DayKey) -> TacticPeriod?,
                                   isDone: (DayKey) -> Bool) -> TacticScore {
        let lastWeek = min(cycle.week(of: today) ?? (today < cycle.start ? 0 : cycle.weeks), cycle.weeks)
        guard lastWeek >= 1 else { return .empty }
        return total((1...lastWeek).map {
            week(window: cycle.window(week: $0), today: today, period: period, isDone: isDone, cycle: cycle)
        })
    }

    /// Mean of the weeks that have a score.
    public static func cycleAverage(weekTotals: [Int?]) -> Int? {
        let values = weekTotals.compactMap { $0 }
        guard !values.isEmpty else { return nil }
        return Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
    }
}
