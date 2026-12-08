import Foundation
import SwiftData

// CloudKit-compatible: every stored property has a default, cross-references by UUID, no relationships.

public enum MetricDirection: String, Codable, Sendable { case atLeast, atMost }

/// How a metric's current value comes about.
public enum MetricSourceKind: String, Codable, Sendable { case manual, count, latestValue, goalAverage }

/// Kennzahl: one measurable result of a goal (lag).
public struct Metric: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var unit: String
    public var start: Double?
    public var target: Double
    public var direction: MetricDirection
    public var source: MetricSourceKind
    public var tacticUID: UUID?
    public var manualValue: Double?

    public init(id: UUID = UUID(), title: String, unit: String, start: Double?, target: Double,
                direction: MetricDirection, source: MetricSourceKind, tacticUID: UUID? = nil, manualValue: Double? = nil) {
        self.id = id
        self.title = title
        self.unit = unit
        self.start = start
        self.target = target
        self.direction = direction
        self.source = source
        self.tacticUID = tacticUID
        self.manualValue = manualValue
    }
}

public enum ScheduleKind: String, Codable, Sendable { case daily, perWeek, once }

public struct Schedule: Codable, Hashable, Sendable {
    public var kind: ScheduleKind
    /// perWeek only, 1…6
    public var timesPerWeek: Int
    /// once only, cycle week 1…12
    public var dueWeek: Int

    public init(kind: ScheduleKind, timesPerWeek: Int = 1, dueWeek: Int = 1) {
        self.kind = kind
        self.timesPerWeek = timesPerWeek
        self.dueWeek = dueWeek
    }

    public static let daily = Schedule(kind: .daily)
    public static func perWeek(_ n: Int) -> Schedule { Schedule(kind: .perWeek, timesPerWeek: n) }
    public static func once(week: Int) -> Schedule { Schedule(kind: .once, dueWeek: week) }
}

public enum TacticKind: String, Codable, Sendable { case check, value }

/// sum: values add up over the day (Protein); replace: a measurement (Gewicht).
public enum ValueMode: String, Codable, Sendable { case sum, replace }

/// A stretch of days in which a tactic is active, with the rhythm and target valid then.
public struct TacticPeriod: Codable, Hashable, Sendable {
    public var fromKey: String
    public var toKey: String?
    public var schedule: Schedule
    public var target: Double?

    public init(fromKey: String, toKey: String? = nil, schedule: Schedule, target: Double? = nil) {
        self.fromKey = fromKey
        self.toKey = toKey
        self.schedule = schedule
        self.target = target
    }

    public func covers(_ day: DayKey) -> Bool {
        fromKey <= day.rawValue && (toKey.map { day.rawValue <= $0 } ?? true)
    }
}

@Model
public final class Cycle {
    public var uid: UUID = UUID()
    public var number: Int = 1
    /// DayKey.rawValue of day 1 (a Monday)
    public var startKey: String = ""
    /// Startphase: tactics are tracked from this day although week 1 starts later. "" = from `startKey`.
    public var trackingStartKey: String = ""
    public var vision: String = ""
    public var threeYearVision: String = ""
    public var createdAt: Date = Date.now
    // Woche 13 review
    public var reviewGood: String = ""
    public var reviewBlocked: String = ""
    public var reviewTakeaway: String = ""
    public var reviewedAt: Date? = nil

    public init() {}
}

@Model
public final class Goal {
    public var uid: UUID = UUID()
    public var cycleUID: UUID = UUID()
    public var order: Int = 1
    public var title: String = ""
    public var metrics: [Metric] = []

    public init() {}
}

@Model
public final class Tactic {
    public var uid: UUID = UUID()
    public var goalUID: UUID = UUID()
    public var title: String = ""
    public var kind: TacticKind = TacticKind.check
    public var unit: String = ""
    public var valueMode: ValueMode = ValueMode.replace
    public var periods: [TacticPeriod] = []
    public var endedKey: String? = nil
    public var createdAt: Date = Date.now

    public init() {}
}

@Model
public final class TacticLog {
    public var tacticUID: UUID = UUID()
    public var dateKey: String = ""
    public var done: Bool = false
    public var value: Double? = nil

    public init() {}
}
