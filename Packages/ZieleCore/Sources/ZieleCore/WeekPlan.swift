import Foundation
import SwiftData

/// The week's Hauptziele and weitere Ziele, plus the user's review of that week.
@Model
public final class WeekPlan {
    public var cycleUID: UUID = UUID()
    /// Cycle week 1…12
    public var week: Int = 1
    public var mainGoals: [PlanItem] = []
    public var extraGoals: [PlanItem] = []
    public var startedAt: Date? = nil
    public var good: String = ""
    public var improve: String = ""
    public var reviewedAt: Date? = nil

    public init() {}
}

public enum WeekLimits {
    public static let mainGoals = 3
    public static let extraGoals = 3
}

/// Which week is due for review and which for planning (spec §4).
public struct WeekAgenda: Equatable, Sendable {
    public var reviewWeek: Int?
    public var planWeek: Int?

    public init(reviewWeek: Int?, planWeek: Int?) {
        self.reviewWeek = reviewWeek
        self.planWeek = planWeek
    }
}

extension CycleStore {
    public func weekPlan(_ cycle: Cycle, week: Int) throws -> WeekPlan? {
        let uid = cycle.uid
        var descriptor = FetchDescriptor<WeekPlan>(predicate: #Predicate { $0.cycleUID == uid && $0.week == week })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func weekPlanDraft(_ cycle: Cycle, week: Int) throws -> WeekPlan {
        if let existing = try weekPlan(cycle, week: week) { return existing }
        let plan = WeekPlan()
        plan.cycleUID = cycle.uid
        plan.week = week
        context.insert(plan)
        try context.save()
        return plan
    }

    /// Trims, drops blank rows, keeps ids and done flags; max 3 + 3.
    public func saveWeekGoals(_ cycle: Cycle, week: Int, main: [PlanItem], extra: [PlanItem]) throws {
        let main = DayStore.cleaned(main)
        let extra = DayStore.cleaned(extra)
        guard main.count <= WeekLimits.mainGoals, extra.count <= WeekLimits.extraGoals else { throw CycleError.tooManyGoals }
        let plan = try weekPlanDraft(cycle, week: week)
        // Ticks are set with setWeekGoalDone; editing the text keeps them.
        let doneIDs = Set((plan.mainGoals + plan.extraGoals).filter(\.done).map(\.id))
        plan.mainGoals = main.map { $0.with(done: $0.done || doneIDs.contains($0.id)) }
        plan.extraGoals = extra.map { $0.with(done: $0.done || doneIDs.contains($0.id)) }
        plan.startedAt = plan.startedAt ?? currentDate
        try context.save()
    }

    public func setWeekGoalDone(_ done: Bool, itemID: UUID, cycle: Cycle, week: Int) throws {
        guard let plan = try weekPlan(cycle, week: week) else { return }
        plan.mainGoals = plan.mainGoals.map { $0.id == itemID ? $0.with(done: done) : $0 }
        plan.extraGoals = plan.extraGoals.map { $0.id == itemID ? $0.with(done: done) : $0 }
        try context.save()
    }

    public func saveWeekReview(_ cycle: Cycle, week: Int, good: String, improve: String) throws {
        let plan = try weekPlanDraft(cycle, week: week)
        plan.good = good.trimmingCharacters(in: .whitespacesAndNewlines)
        plan.improve = improve.trimmingCharacters(in: .whitespacesAndNewlines)
        plan.reviewedAt = currentDate
        try context.save()
    }

    /// Sunday: review this week, plan the next. Mon–Sat: review last week (if not done), plan this week.
    public func agenda(_ cycle: Cycle) throws -> WeekAgenda {
        let cal = calendar(for: cycle)
        guard let week = cal.week(of: today) else { return WeekAgenda(reviewWeek: nil, planWeek: nil) }
        let lastDayOfWeek = cal.window(week: week).days.last == today
        let review = lastDayOfWeek ? week : week - 1
        let plan = lastDayOfWeek ? week + 1 : week
        let reviewDue = try (1...cal.weeks).contains(review) && weekPlan(cycle, week: review)?.reviewedAt == nil
        let planDue = try (1...cal.weeks).contains(plan) && weekPlan(cycle, week: plan)?.startedAt == nil
        return WeekAgenda(reviewWeek: reviewDue ? review : nil, planWeek: planDue ? plan : nil)
    }

    /// The running week's plan, if it was started.
    public func currentWeekGoals(_ cycle: Cycle) throws -> WeekPlan? {
        let cal = calendar(for: cycle)
        guard let week = cal.week(of: today), week <= cal.weeks,
              let plan = try weekPlan(cycle, week: week), plan.startedAt != nil else { return nil }
        return plan
    }
}
