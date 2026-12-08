import Foundation
import SwiftData

// Models stay CloudKit-compatible: every property has a default, no unique constraints.

public struct PlanItem: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var text: String
    public var done: Bool = false
    public var tacticID: UUID? = nil

    public init(id: UUID = UUID(), text: String, done: Bool = false, tacticID: UUID? = nil) {
        self.id = id
        self.text = text
        self.done = done
        self.tacticID = tacticID
    }
}

public enum ItemRole: String, Codable, Sendable {
    case main, secondary, todo
}

@Model
public final class DayPlan {
    /// `DayKey.rawValue`
    public var dateKey: String = ""
    /// Hauptziel (muss)
    public var main: PlanItem? = nil
    /// Ziele (sollte), max. 2
    public var secondary: [PlanItem] = []
    /// To-dos, max. 4
    public var todos: [PlanItem] = []
    /// nil while the plan is only a draft (e.g. carried-over items).
    public var startedAt: Date? = nil
    public var createdAt: Date = Date.now

    public init(dateKey: String) {
        self.dateKey = dateKey
    }

    public var day: DayKey? { DayKey(dateKey) }
}

@Model
public final class DayReflection {
    public var dateKey: String = ""
    public var good: String = ""
    public var grateful: String = ""
    public var improve: String = ""
    public var noteForTomorrow: String = ""
    public var closedAt: Date? = nil

    public init(dateKey: String) {
        self.dateKey = dateKey
    }
}
