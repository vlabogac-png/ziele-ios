import Foundation

/// Moves open items into another day's plan ("Auf morgen schieben").
public enum CarryOver {
    /// Copies keep their id and are reset to not done; ids already in `plan` are skipped.
    /// Returns the items that did not fit (caps 2 Ziele / 4 To-dos).
    public static func apply(_ items: [OpenItem], into plan: DayPlan) -> [PlanItem] {
        var existing = Set(plan.secondary.map(\.id) + plan.todos.map(\.id))
        if let main = plan.main { existing.insert(main.id) }
        var overflow: [PlanItem] = []

        for open in items where !existing.contains(open.item.id) {
            let copy = open.item.with(done: false)
            switch open.role {
            case .main where plan.main == nil:
                plan.main = copy
            case .main, .secondary:
                if plan.secondary.count < PlanLimits.secondary {
                    plan.secondary.append(copy)
                } else {
                    overflow.append(copy)
                }
            case .todo:
                if plan.todos.count < PlanLimits.todos {
                    plan.todos.append(copy)
                } else {
                    overflow.append(copy)
                }
            }
            existing.insert(copy.id)
        }
        return overflow
    }
}
