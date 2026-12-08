import Foundation
import SwiftData

/// Cycles, goals, metrics, tactics and their logs.
@MainActor
public final class CycleStore {
    public let context: ModelContext
    public let calendar: Calendar
    private let now: () -> Date
    /// Weeks per cycle: 12, or 2 in a test build („Testzyklus“).
    public let cycleWeeks: Int

    public init(context: ModelContext, calendar: Calendar = .current, now: @escaping () -> Date = { .now },
                cycleWeeks: Int = CycleCalendar.defaultWeeks) {
        self.context = context
        self.calendar = calendar
        self.now = now
        self.cycleWeeks = cycleWeeks
    }

    public var currentDate: Date { now() }
    public var today: DayKey { DayKey(now(), calendar: calendar) }

    // MARK: Cycles

    /// The cycle with the highest number.
    public func currentCycle() throws -> Cycle? {
        var descriptor = FetchDescriptor<Cycle>(sortBy: [SortDescriptor(\.number, order: .reverse)])
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// The newest cycle that has begun; a planned follow-up doesn't count. Falls back to the
    /// newest cycle when none has begun yet.
    public func startedCycle() throws -> Cycle? {
        let all = try context.fetch(FetchDescriptor<Cycle>(sortBy: [SortDescriptor(\.number, order: .reverse)]))
        return all.first { calendar(for: $0).state(on: today) != .planned } ?? all.first
    }

    /// The cycle whose tactics are due today: the newest one already tracking (incl. Startphase),
    /// otherwise the newest started one.
    public func activeCycle() throws -> Cycle? {
        let all = try context.fetch(FetchDescriptor<Cycle>(sortBy: [SortDescriptor(\.number, order: .reverse)]))
        if let tracking = all.first(where: { trackingStart(of: $0) <= today }) { return tracking }
        return try startedCycle()
    }

    public func trackingStart(of cycle: Cycle) -> DayKey {
        DayKey(cycle.trackingStartKey) ?? calendar(for: cycle).start
    }

    /// nil before tracking begins.
    public func phase(of cycle: Cycle, on day: DayKey) -> CyclePhase? {
        let cal = calendar(for: cycle)
        guard day >= trackingStart(of: cycle) else { return nil }
        switch cal.state(on: day) {
        case .planned: return .startphase(daysUntilWeek1: day.distance(to: cal.start))
        case .active: return .week(cal.week(of: day) ?? 1)
        case .week13: return .week13
        case .ended: return .ended
        }
    }

    public func calendar(for cycle: Cycle) -> CycleCalendar {
        CycleCalendar(start: DayKey(cycle.startKey) ?? today, calendar: calendar, weeks: cycleWeeks)
    }

    /// True when there is no cycle or the current one is over (after Woche 13).
    public func needsOnboarding() throws -> Bool {
        guard let cycle = try currentCycle() else { return true }
        return calendar(for: cycle).state(on: today) == .ended
    }

    /// Creates the cycle with its goals and tactics. Tactics are active from `trackingStart`
    /// (or today), never before the cycle start.
    @discardableResult
    public func createCycle(_ draft: CycleDraft, trackingStart: DayKey? = nil, enforceOnboardingLimits: Bool = true) throws -> Cycle {
        try draft.validate(enforceOnboardingLimits: enforceOnboardingLimits)
        guard CycleCalendar.monday(onOrBefore: draft.start, calendar: calendar) == draft.start else {
            throw CycleError.notMonday
        }
        // Not already over, not more than a year ahead.
        guard CycleCalendar(start: draft.start, calendar: calendar, weeks: cycleWeeks).state(on: today) != .ended,
              today.distance(to: draft.start) <= 365 else { throw CycleError.startOutOfRange }
        let cycle = Cycle()
        cycle.number = (try currentCycle()?.number ?? 0) + 1
        cycle.startKey = draft.start.rawValue
        cycle.vision = draft.vision.trimmingCharacters(in: .whitespacesAndNewlines)
        cycle.threeYearVision = draft.threeYearVision.trimmingCharacters(in: .whitespacesAndNewlines)
        context.insert(cycle)

        // An explicit tracking start may precede the start (Startphase); otherwise from the start or today.
        let from = trackingStart ?? max(draft.start, today)
        if from < draft.start { cycle.trackingStartKey = from.rawValue }
        for (goalIndex, goalDraft) in draft.goals.enumerated() {
            let goal = Goal()
            goal.cycleUID = cycle.uid
            goal.order = goalIndex + 1
            goal.title = goalDraft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let tactics = goalDraft.tactics.map { insertTactic($0, goal: goal, from: from) }
            var metrics = goalDraft.metrics
            for link in draft.metricLinks where link.goal == goalIndex {
                guard metrics.indices.contains(link.metric), tactics.indices.contains(link.tactic) else { continue }
                metrics[link.metric].tacticUID = tactics[link.tactic].uid
            }
            goal.metrics = metrics
            context.insert(goal)
        }
        try context.save()
        return cycle
    }

    public func updateVision(_ cycle: Cycle, vision: String, threeYear: String) throws {
        cycle.vision = vision.trimmingCharacters(in: .whitespacesAndNewlines)
        cycle.threeYearVision = threeYear.trimmingCharacters(in: .whitespacesAndNewlines)
        try context.save()
    }

    // MARK: Goals

    public func goals(of cycle: Cycle) throws -> [Goal] {
        let uid = cycle.uid
        return try context.fetch(FetchDescriptor<Goal>(predicate: #Predicate { $0.cycleUID == uid },
                                                       sortBy: [SortDescriptor(\.order)]))
    }

    public func addGoal(title: String, metrics: [Metric], to cycle: Cycle) throws -> Goal {
        let existing = try goals(of: cycle)
        guard existing.count < CycleLimits.goals else { throw CycleError.tooManyGoals }
        let metrics = Self.withoutBlankRows(metrics)
        try validate(title: title, metrics: metrics)
        let goal = Goal()
        goal.cycleUID = cycle.uid
        goal.order = (existing.map(\.order).max() ?? 0) + 1
        goal.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.metrics = metrics
        context.insert(goal)
        try context.save()
        return goal
    }

    public func updateGoal(_ goal: Goal, title: String, metrics: [Metric]) throws {
        let metrics = Self.withoutBlankRows(metrics)
        try validate(title: title, metrics: metrics)
        goal.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.metrics = metrics
        try context.save()
    }

    /// Only possible while none of the goal's tactics has an entry.
    public func deleteGoal(_ goal: Goal) throws {
        let tactics = try tactics(of: goal, includeEnded: true)
        for tactic in tactics where try hasLogs(tactic) { throw CycleError.hasEntries }
        tactics.forEach(context.delete)
        context.delete(goal)
        try context.save()
    }

    /// Untouched Kennzahl rows from the editor (no title) are not part of the goal.
    static func withoutBlankRows(_ metrics: [Metric]) -> [Metric] {
        metrics.filter { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func validate(title: String, metrics: [Metric]) throws {
        try CycleDraft.validate(title: title)
        guard metrics.count <= CycleLimits.metricsPerGoal else { throw CycleError.tooManyMetrics }
        for metric in metrics { try CycleDraft.validate(metric) }
    }

    // MARK: Tactics

    public func tactics(of goal: Goal, includeEnded: Bool = false) throws -> [Tactic] {
        let uid = goal.uid
        let all = try context.fetch(FetchDescriptor<Tactic>(predicate: #Predicate { $0.goalUID == uid },
                                                            sortBy: [SortDescriptor(\.createdAt)]))
        return includeEnded ? all : all.filter { $0.endedKey == nil }
    }

    func insertTactic(_ draft: TacticDraft, goal: Goal, from: DayKey) -> Tactic {
        let tactic = Tactic()
        tactic.goalUID = goal.uid
        tactic.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        tactic.kind = draft.kind
        tactic.unit = draft.unit
        tactic.valueMode = draft.valueMode
        tactic.periods = [TacticPeriod(fromKey: from.rawValue, schedule: draft.schedule, target: draft.target)]
        context.insert(tactic)
        return tactic
    }

    func hasLogs(_ tactic: Tactic) throws -> Bool {
        let uid = tactic.uid
        return try context.fetchCount(FetchDescriptor<TacticLog>(predicate: #Predicate { $0.tacticUID == uid })) > 0
    }
}

// MARK: - Tactics: lifecycle

extension CycleStore {
    public func allTactics(of cycle: Cycle, includeEnded: Bool = false) throws -> [Tactic] {
        try goals(of: cycle).flatMap { try tactics(of: $0, includeEnded: includeEnded) }
    }

    /// New tactic, active from today.
    public func addTactic(_ draft: TacticDraft, to goal: Goal) throws -> Tactic {
        try CycleDraft.validate(title: draft.title)
        let tactic = insertTactic(draft, goal: goal, from: today)
        try context.save()
        return tactic
    }

    /// True if adding one more tactic to `goal` goes above the soft limits (3 per goal, 8 in total).
    public func softLimitWarning(adding goal: Goal) throws -> Bool {
        let inGoal = try tactics(of: goal).filter { isActive($0, on: today) }.count
        let cycleUID = goal.cycleUID
        let goalUIDs = Set(try context.fetch(FetchDescriptor<Goal>(predicate: #Predicate { $0.cycleUID == cycleUID })).map(\.uid))
        let total = try context.fetch(FetchDescriptor<Tactic>())
            .filter { goalUIDs.contains($0.goalUID) && $0.endedKey == nil && isActive($0, on: today) }.count
        return inGoal + 1 > CycleLimits.softTacticsPerGoal || total + 1 > CycleLimits.softTacticsTotal
    }

    /// Title changes apply everywhere. Rhythm/target/mode changes apply from today:
    /// today's period is edited in place, otherwise the running period ends yesterday.
    public func updateTactic(_ t: Tactic, title: String?, schedule: Schedule?, target: Double??, valueMode: ValueMode?) throws {
        if let title {
            try CycleDraft.validate(title: title)
            t.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let valueMode { t.valueMode = valueMode }
        if schedule != nil || target != nil {
            guard let index = runningPeriodIndex(t) ?? plannedPeriodIndex(t) else { throw CycleError.notEditable }
            var next = t.periods[index]
            if let schedule { next.schedule = schedule }
            if let target { next.target = target }
            if t.periods[index].fromKey >= today.rawValue {
                t.periods[index] = next
            } else {
                t.periods[index].toKey = yesterday.rawValue
                next.fromKey = today.rawValue
                next.toKey = nil
                t.periods.append(next)
            }
        }
        try context.save()
    }

    /// Today no longer counts. A period that started today becomes empty (from today to yesterday)
    /// but is kept, so resume still knows the last rhythm and target.
    public func pause(_ t: Tactic) throws {
        guard let index = runningPeriodIndex(t) else { return }
        t.periods[index].toKey = yesterday.rawValue
        try context.save()
    }

    /// New period from today with the last rhythm and target. No-op if already active.
    public func resume(_ t: Tactic) throws {
        guard t.endedKey == nil else { throw CycleError.notEditable }
        guard !isActive(t, on: today), !isPlanned(t), let last = t.periods.last else { return }
        t.periods.append(TacticPeriod(fromKey: today.rawValue, schedule: last.schedule, target: last.target))
        try context.save()
    }

    public func end(_ t: Tactic) throws {
        try pause(t)
        t.endedKey = today.rawValue
        try context.save()
    }

    public func delete(_ t: Tactic) throws {
        guard try !hasLogs(t) else { throw CycleError.hasEntries }
        context.delete(t)
        try context.save()
    }

    public func period(of t: Tactic, on day: DayKey) -> TacticPeriod? {
        t.periods.last { $0.covers(day) }
    }

    public func isActive(_ t: Tactic, on day: DayKey) -> Bool { period(of: t, on: day) != nil }

    private var yesterday: DayKey { today.adding(days: -1, calendar: calendar) }

    private func runningPeriodIndex(_ t: Tactic) -> Int? {
        t.periods.lastIndex { $0.covers(today) }
    }

    /// An open period that starts after today (cycle starts later).
    private func plannedPeriodIndex(_ t: Tactic) -> Int? {
        t.periods.lastIndex { $0.fromKey > today.rawValue && $0.toKey == nil }
    }

    /// Not active yet because its cycle starts in the future — not paused.
    public func isPlanned(_ t: Tactic) -> Bool {
        t.endedKey == nil && !isActive(t, on: today) && plannedPeriodIndex(t) != nil
    }
}

// MARK: - Tactics: logs

extension CycleStore {
    /// Same window as Tag planen: days of the current week up to today.
    public func isEditable(_ day: DayKey) -> Bool {
        WeekWindow.containing(today, anchor: nil, calendar: calendar).contains(day) && day <= today
    }

    public func log(_ t: Tactic, on day: DayKey) throws -> TacticLog? {
        let uid = t.uid
        let key = day.rawValue
        var descriptor = FetchDescriptor<TacticLog>(predicate: #Predicate { $0.tacticUID == uid && $0.dateKey == key })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func logs(of t: Tactic) throws -> [TacticLog] {
        let uid = t.uid
        return try context.fetch(FetchDescriptor<TacticLog>(predicate: #Predicate { $0.tacticUID == uid },
                                                            sortBy: [SortDescriptor(\.dateKey)]))
    }

    /// Check tactics. Unticking removes the entry.
    public func setDone(_ done: Bool, tactic: Tactic, on day: DayKey) throws {
        guard isEditable(day) else { throw CycleError.notEditable }
        try writeLog(tactic, day: day, done: done, value: nil)
    }

    /// Value tactics: `sum` adds to the day's total, `replace` sets the measurement.
    public func enterValue(_ value: Double, tactic: Tactic, on day: DayKey) throws {
        guard isEditable(day) else { throw CycleError.notEditable }
        let existing = try log(tactic, on: day)?.value
        let total = tactic.valueMode == .sum ? (existing ?? 0) + value : value
        try writeLog(tactic, day: day, done: false, value: total)
    }

    /// Sets the exact day value; nil removes the entry.
    public func setValueTotal(_ value: Double?, tactic: Tactic, on day: DayKey) throws {
        guard isEditable(day) else { throw CycleError.notEditable }
        try writeLog(tactic, day: day, done: false, value: value)
    }

    /// Check: ticked. Value: reached the target valid that day, or any value without target.
    public func isDone(_ t: Tactic, on day: DayKey) throws -> Bool {
        guard let entry = try log(t, on: day) else { return false }
        return entry.done
    }

    /// Writes without the editable-window check (developer seed imports past days).
    /// For value tactics `done` is derived from the value.
    func writeLog(_ t: Tactic, day: DayKey, done: Bool, value: Double?) throws {
        let existing = try log(t, on: day)
        let isDone: Bool
        if t.kind == .value {
            let target = period(of: t, on: day)?.target
            isDone = value.map { v in target.map { v >= $0 } ?? true } ?? false
        } else {
            isDone = done
        }
        if !isDone && value == nil {
            if let existing { context.delete(existing) }
        } else {
            let entry = existing ?? {
                let created = TacticLog()
                created.tacticUID = t.uid
                created.dateKey = day.rawValue
                context.insert(created)
                return created
            }()
            entry.done = isDone
            entry.value = value
        }
        try context.save()
    }
}

// MARK: - Tactics due on a day

extension CycleStore {
    /// Tactics shown under "Taktiken heute" for `day`.
    public func tacticsDue(on day: DayKey, cycle: Cycle) throws -> [Tactic] {
        let cal = calendar(for: cycle)
        let week: Int?
        let window: [DayKey]
        switch phase(of: cycle, on: day) {
        case .week(let w):
            week = w
            window = cal.window(week: w).days
        case .startphase:
            // The days before week 1 count as one short week for x-per-week tactics.
            week = nil
            let first = trackingStart(of: cycle)
            window = (0..<first.distance(to: cal.start)).map { first.adding(days: $0, calendar: calendar) }
        default:
            return []
        }
        return try allTactics(of: cycle).filter { t in
            guard let p = period(of: t, on: day) else { return false }
            switch p.schedule.kind {
            case .daily:
                return true
            case .perWeek:
                if try isDone(t, on: day) { return true }
                let done = try window.filter { $0 != day }.filter { try isDone(t, on: $0) }.count
                return done < p.schedule.timesPerWeek
            case .once:
                guard let week, p.schedule.dueWeek == week else { return false }
                if try isDone(t, on: day) { return true }
                return try !window.contains { try isDone(t, on: $0) }
            }
        }
    }
}

// MARK: - Scores

extension CycleStore {
    /// Per tactic and total for one cycle week (ended tactics included for their active days).
    public func weekScores(cycle: Cycle, week: Int) throws -> (perTactic: [UUID: TacticScore], total: TacticScore) {
        let cal = calendar(for: cycle)
        var perTactic: [UUID: TacticScore] = [:]
        for t in try allTactics(of: cycle, includeEnded: true) {
            let doneDays = try doneDays(t)
            perTactic[t.uid] = ScoreEngine.week(window: cal.window(week: week), today: today,
                                                period: { self.period(of: t, on: $0) },
                                                isDone: { doneDays.contains($0.rawValue) }, cycle: cal)
        }
        return (perTactic, ScoreEngine.total(Array(perTactic.values)))
    }

    /// Per tactic over the cycle so far, the 12 weekly totals and their average.
    public func cycleScores(cycle: Cycle) throws -> (perTactic: [UUID: TacticScore], weekTotals: [Int?], average: Int?) {
        let cal = calendar(for: cycle)
        var perTactic: [UUID: TacticScore] = [:]
        var weekly = Array(repeating: [TacticScore](), count: cal.weeks)
        for t in try allTactics(of: cycle, includeEnded: true) {
            let doneDays = try doneDays(t)
            let period: (DayKey) -> TacticPeriod? = { self.period(of: t, on: $0) }
            let isDone: (DayKey) -> Bool = { doneDays.contains($0.rawValue) }
            perTactic[t.uid] = ScoreEngine.cycleTactic(cycle: cal, today: today, period: period, isDone: isDone)
            for week in 1...cal.weeks {
                weekly[week - 1].append(ScoreEngine.week(window: cal.window(week: week), today: today,
                                                         period: period, isDone: isDone, cycle: cal))
            }
        }
        let totals = weekly.map { ScoreEngine.total($0).percent }
        return (perTactic, totals, ScoreEngine.cycleAverage(weekTotals: totals))
    }

    func doneDays(_ t: Tactic) throws -> Set<String> {
        Set(try logs(of: t).filter(\.done).map(\.dateKey))
    }
}

// MARK: - Metrics

extension CycleStore {
    public func status(of metric: Metric, in goal: Goal, cycle: Cycle) throws -> MetricStatus {
        let cal = calendar(for: cycle)
        let (current, start) = try currentValue(of: metric, in: goal, cycle: cycle, calendar: cal)
        return MetricEngine.status(metric, current: current, start: start, dayIndex: cal.dayIndex(today), days: cal.days)
    }

    public func status(of goal: Goal, cycle: Cycle) throws -> GoalStatus {
        MetricEngine.goalStatus(try goal.metrics.map { try status(of: $0, in: goal, cycle: cycle) })
    }

    /// Current value and effective start (first measurement when the metric has no start).
    private func currentValue(of metric: Metric, in goal: Goal, cycle: Cycle, calendar cal: CycleCalendar)
        throws -> (Double?, Double?) {
        let tactic = try metric.tacticUID.flatMap { uid in
            try context.fetch(FetchDescriptor<Tactic>(predicate: #Predicate { $0.uid == uid })).first
        }
        let todayKey = today.rawValue
        let cycleLogs = try tactic.map { t in
            try logs(of: t).filter { $0.dateKey >= trackingStart(of: cycle).rawValue && $0.dateKey <= todayKey }
        } ?? []

        switch metric.source {
        case .manual:
            return (metric.manualValue ?? metric.start, metric.start)
        case .count:
            guard tactic != nil else { return (metric.start, metric.start) }
            return ((metric.start ?? 0) + Double(cycleLogs.filter(\.done).count), metric.start)
        case .latestValue:
            let measured = cycleLogs.compactMap(\.value)
            return (measured.last ?? metric.start, metric.start ?? measured.first)
        case .goalAverage:
            let scores = try cycleScores(cycle: cycle).perTactic
            let percents = try tactics(of: goal, includeEnded: true).compactMap { scores[$0.uid]?.percent }
            guard !percents.isEmpty else { return (nil, metric.start) }
            return (Double(percents.reduce(0, +)) / Double(percents.count), metric.start)
        }
    }
}
