import Foundation
import SwiftData

public enum PlanError: Error, Equatable {
    case mainRequired, tooManySecondary, tooManyTodos, notEditable
}

public struct ReflectionInput: Equatable, Sendable {
    public var good: String
    public var grateful: String
    public var improve: String
    public var noteForTomorrow: String

    public init(good: String, grateful: String, improve: String, noteForTomorrow: String) {
        self.good = good
        self.grateful = grateful
        self.improve = improve
        self.noteForTomorrow = noteForTomorrow
    }
}

public enum PlanLimits {
    public static let secondary = 2
    public static let todos = 4
}

/// All reads and writes of day plans. Enforces the caps and which days may be edited.
@MainActor
public final class DayStore {
    public let context: ModelContext
    public let calendar: Calendar
    private let now: () -> Date

    public init(context: ModelContext, calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.context = context
        self.calendar = calendar
        self.now = now
    }

    /// The store's clock (shifted in debug builds via `-debugOffsetMinutes`).
    public var currentDate: Date { now() }

    public var today: DayKey { DayKey(now(), calendar: calendar) }

    /// Monday–Sunday in Phase 1; Phase 2 passes the cycle start as anchor.
    public var currentWeek: WeekWindow { WeekWindow.containing(today, anchor: nil, calendar: calendar) }

    /// Days of the current week up to and including today.
    public func isEditable(_ day: DayKey) -> Bool {
        currentWeek.contains(day) && day <= today
    }

    public func plan(for day: DayKey) throws -> DayPlan? {
        let raw = day.rawValue
        var descriptor = FetchDescriptor<DayPlan>(predicate: #Predicate { $0.dateKey == raw })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// The day's plan, inserted as an unstarted draft if none exists yet.
    public func draft(for day: DayKey) throws -> DayPlan {
        if let existing = try plan(for: day) { return existing }
        let plan = DayPlan(dateKey: day.rawValue)
        context.insert(plan)
        try context.save()
        return plan
    }

    public func startDay(_ day: DayKey, main: PlanItem, secondary: [PlanItem], todos: [PlanItem]) throws {
        guard isEditable(day) else { throw PlanError.notEditable }
        var seen = Set<UUID>()
        let main = Self.uniqued(Self.cleaned([main]), seen: &seen).first
        let secondary = Self.uniqued(Self.cleaned(secondary), seen: &seen)
        let todos = Self.uniqued(Self.cleaned(todos), seen: &seen)
        guard let main else { throw PlanError.mainRequired }
        guard secondary.count <= PlanLimits.secondary else { throw PlanError.tooManySecondary }
        guard todos.count <= PlanLimits.todos else { throw PlanError.tooManyTodos }

        let plan = try draft(for: day)
        plan.main = main
        plan.secondary = secondary
        plan.todos = todos
        plan.startedAt = plan.startedAt ?? now()
        try context.save()
    }

    public func setDone(_ done: Bool, itemID: UUID, on day: DayKey) throws {
        guard isEditable(day) else { throw PlanError.notEditable }
        guard let plan = try plan(for: day) else { return }
        if plan.main?.id == itemID { plan.main?.done = done }
        plan.secondary = plan.secondary.map { $0.id == itemID ? $0.with(done: done) : $0 }
        plan.todos = plan.todos.map { $0.id == itemID ? $0.with(done: done) : $0 }
        try context.save()
    }

    public func plans(in week: WeekWindow) throws -> [DayKey: DayPlan] {
        let keys = week.days.map(\.rawValue)
        let descriptor = FetchDescriptor<DayPlan>(predicate: #Predicate { keys.contains($0.dateKey) })
        let plans = try context.fetch(descriptor)
        return Dictionary(plans.compactMap { plan in plan.day.map { ($0, plan) } }, uniquingKeysWith: { a, _ in a })
    }

    public func reflection(for day: DayKey) throws -> DayReflection? {
        let raw = day.rawValue
        var descriptor = FetchDescriptor<DayReflection>(predicate: #Predicate { $0.dateKey == raw })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Saves the Abendreflexion and copies the chosen open items into the next day.
    /// Closing again updates the reflection without duplicating carried items.
    /// Returns the items that did not fit into the next day.
    @discardableResult
    public func closeDay(_ day: DayKey, _ input: ReflectionInput, carry itemIDs: Set<UUID>) throws -> [PlanItem] {
        // Yesterday stays closable even when midnight crossed into a new week (Sunday's reflection at 00:02).
        guard isEditable(day) || day == today.adding(days: -1, calendar: calendar) else { throw PlanError.notEditable }
        let reflection: DayReflection
        if let existing = try self.reflection(for: day) {
            reflection = existing
        } else {
            reflection = DayReflection(dateKey: day.rawValue)
            context.insert(reflection)
        }
        reflection.good = input.good
        reflection.grateful = input.grateful
        reflection.improve = input.improve
        reflection.noteForTomorrow = input.noteForTomorrow
        reflection.closedAt = now()

        var overflow: [PlanItem] = []
        if let plan = try plan(for: day) {
            let chosen = DaySummary(plan).open.filter { itemIDs.contains($0.item.id) }
            if !chosen.isEmpty {
                overflow = CarryOver.apply(chosen, into: try draft(for: carryTarget(for: day)))
            }
        }
        try context.save()
        return overflow
    }

    /// Where open items of `day` go: the next day, or today when closing a day further back.
    public func carryTarget(for day: DayKey) -> DayKey {
        max(day.adding(days: 1, calendar: calendar), today)
    }

    /// Open items of `day` already carried by an earlier close; nil if the day was never closed.
    public func carriedIDs(from day: DayKey) throws -> Set<UUID>? {
        guard try reflection(for: day)?.closedAt != nil else { return nil }
        guard let source = try plan(for: day), let target = try plan(for: carryTarget(for: day)) else { return [] }
        var targetIDs = Set(target.secondary.map(\.id))
        targetIDs.formUnion(target.todos.map(\.id))
        if let main = target.main { targetIDs.insert(main.id) }
        let openIDs = Set(DaySummary(source).open.map(\.item.id))
        return openIDs.intersection(targetIDs)
    }

    /// The previous day's "Notiz für morgen", nil if blank.
    public func noteFromYesterday(for day: DayKey) throws -> String? {
        let note = try reflection(for: day.adding(days: -1, calendar: calendar))?
            .noteForTomorrow.trimmingCharacters(in: .whitespacesAndNewlines)
        return note?.isEmpty == false ? note : nil
    }

    /// Days from `from` on (for `days` days) that were started / closed — input for ReminderPlanner.
    public func reminderState(from: DayKey, days: Int) throws -> (started: Set<DayKey>, closed: Set<DayKey>) {
        let keys = (0..<days).map { from.adding(days: $0, calendar: calendar).rawValue }
        let plans = try context.fetch(FetchDescriptor<DayPlan>(predicate: #Predicate { keys.contains($0.dateKey) }))
        let reflections = try context.fetch(FetchDescriptor<DayReflection>(predicate: #Predicate { keys.contains($0.dateKey) }))
        return (Set(plans.filter { $0.startedAt != nil }.compactMap(\.day)),
                Set(reflections.filter { $0.closedAt != nil }.compactMap { DayKey($0.dateKey) }))
    }

    public func allPlans() throws -> [DayPlan] {
        try context.fetch(FetchDescriptor<DayPlan>(sortBy: [SortDescriptor(\.dateKey)]))
    }

    public func allReflections() throws -> [DayReflection] {
        try context.fetch(FetchDescriptor<DayReflection>(sortBy: [SortDescriptor(\.dateKey)]))
    }

    /// Gives a fresh id to any item whose id already appeared, so ticking one row never ticks another.
    static func uniqued(_ items: [PlanItem], seen: inout Set<UUID>) -> [PlanItem] {
        items.map { item in
            var copy = item
            if seen.contains(copy.id) { copy.id = UUID() }
            seen.insert(copy.id)
            return copy
        }
    }

    /// Trims text and drops rows that are blank afterwards.
    static func cleaned(_ items: [PlanItem]) -> [PlanItem] {
        items.compactMap { item in
            let text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            var copy = item
            copy.text = text
            return copy
        }
    }
}

extension PlanItem {
    func with(done: Bool) -> PlanItem {
        var copy = self
        copy.done = done
        return copy
    }
}
