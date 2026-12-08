import Foundation
import SwiftData

/// Keeps a plan item (Hauptziel/Ziel/To-do) and the check tactic it was picked from in step.
@MainActor
public enum CompletionSync {
    public static func setPlanItem(_ done: Bool, itemID: UUID, on day: DayKey, days: DayStore, cycles: CycleStore) throws {
        try days.setDone(done, itemID: itemID, on: day)
        guard let plan = try days.plan(for: day),
              let item = ([plan.main].compactMap { $0 } + plan.secondary + plan.todos).first(where: { $0.id == itemID }),
              let tacticID = item.tacticID,
              let tactic = try cycles.tactic(uid: tacticID), tactic.kind == .check else { return }
        try cycles.setDone(done, tactic: tactic, on: day)
    }

    public static func setTactic(_ done: Bool, tactic: Tactic, on day: DayKey, days: DayStore, cycles: CycleStore) throws {
        try cycles.setDone(done, tactic: tactic, on: day)
        guard let plan = try days.plan(for: day) else { return }
        let linked = ([plan.main].compactMap { $0 } + plan.secondary + plan.todos).filter { $0.tacticID == tactic.uid }
        for item in linked { try days.setDone(done, itemID: item.id, on: day) }
    }
}

extension CycleStore {
    public func tactic(uid: UUID) throws -> Tactic? {
        var descriptor = FetchDescriptor<Tactic>(predicate: #Predicate { $0.uid == uid })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
