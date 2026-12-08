import Foundation

public struct OpenItem: Equatable, Sendable {
    public let role: ItemRole
    public let item: PlanItem

    public init(role: ItemRole, item: PlanItem) {
        self.role = role
        self.item = item
    }
}

/// Counts for one day: "4 / 6 erledigt", Hauptziel done, and what is still open.
public struct DaySummary: Equatable {
    public let mainDone: Bool
    public let done: Int
    public let total: Int
    /// Not done, in order main, secondary, todos.
    public let open: [OpenItem]
}

extension DaySummary {
    public init(_ plan: DayPlan) {
        let all = (plan.main.map { [OpenItem(role: .main, item: $0)] } ?? [])
            + plan.secondary.map { OpenItem(role: .secondary, item: $0) }
            + plan.todos.map { OpenItem(role: .todo, item: $0) }
        self.init(mainDone: plan.main?.done ?? false,
                  done: all.filter(\.item.done).count,
                  total: all.count,
                  open: all.filter { !$0.item.done })
    }
}

/// "Tage geplant 3 / 7" and "Hauptziele 2 / 3" for one week.
public struct WeekOverview: Equatable {
    public let plannedDays: Int
    /// Out of `plannedDays`.
    public let mainsDone: Int
    public let days: [DayKey]
}

extension WeekOverview {
    public init(week: WeekWindow, plans: [DayKey: DayPlan]) {
        let started = week.days.compactMap { plans[$0] }.filter { $0.startedAt != nil }
        self.init(plannedDays: started.count,
                  mainsDone: started.filter { $0.main?.done == true }.count,
                  days: week.days)
    }
}
