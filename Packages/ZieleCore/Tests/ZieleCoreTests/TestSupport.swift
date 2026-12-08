import Foundation
@testable import ZieleCore

/// Repository root, derived from this file's location.
let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // ZieleCoreTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // ZieleCore
    .deletingLastPathComponent() // Packages
    .deletingLastPathComponent() // repo root

/// WCAG 2.1 contrast ratio between two "#RRGGBB" colors.
func contrast(_ a: String, _ b: String) -> Double {
    func luminance(_ hex: String) -> Double {
        let value = Int(hex.dropFirst(), radix: 16)!
        let channels = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF].map { c -> Double in
            let s = Double(c) / 255
            return s <= 0.03928 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    }
    let (la, lb) = (luminance(a), luminance(b))
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    calendar.locale = Locale(identifier: "de_DE")
    calendar.firstWeekday = 2
    return calendar
}()

/// Parses "2026-10-14T08:00" as Berlin local time.
func date(_ iso: String) -> Date {
    let parts = iso.split(separator: "T")
    let d = parts[0].split(separator: "-").map { Int($0)! }
    let t = parts[1].split(separator: ":").map { Int($0)! }
    return berlin.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: t[0], minute: t[1]))!
}

func day(_ raw: String) -> DayKey { DayKey(raw)! }

import SwiftData

@MainActor private var retainedContainers: [ModelContainer] = []

/// In-memory store whose clock is fixed at `now` (Berlin time).
@MainActor
func makeStore(now: String = "2026-10-14T08:00") -> DayStore {
    let container = try! ModelContainer(
        for: DayPlan.self, DayReflection.self, Cycle.self, Goal.self, Tactic.self, TacticLog.self, WeekPlan.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    retainedContainers.append(container) // a context outlives its container otherwise → crash
    let fixed = date(now)
    return DayStore(context: container.mainContext, calendar: berlin, now: { fixed })
}

/// A second store on the same data with a different clock.
@MainActor
func makeStore(now: String, sharing other: DayStore) -> DayStore {
    let fixed = date(now)
    return DayStore(context: other.context, calendar: berlin, now: { fixed })
}

func item(_ text: String, done: Bool = false) -> PlanItem { PlanItem(text: text, done: done) }

/// Day and cycle store on one in-memory container, both clocked at `now`.
@MainActor
func makeStores(now: String = "2026-10-14T08:00") -> (days: DayStore, cycles: CycleStore) {
    let days = makeStore(now: now)
    let fixed = date(now)
    return (days, CycleStore(context: days.context, calendar: berlin, now: { fixed }))
}

@MainActor
func makeCycleStore(now: String = "2026-10-14T08:00") -> CycleStore { makeStores(now: now).cycles }

func countMetric(_ title: String = "Posts", target: Double = 90) -> Metric {
    Metric(title: title, unit: "", start: 0, target: target, direction: .atLeast, source: .count)
}

func checkTactic(_ title: String, _ schedule: Schedule = .daily) -> TacticDraft {
    TacticDraft(title: title, kind: .check, unit: "", valueMode: .replace, schedule: schedule, target: nil)
}

func draft(start: String = "2026-10-12", goals: [GoalDraft], links: [MetricLink] = []) -> CycleDraft {
    CycleDraft(start: day(start), vision: "Vision", threeYearVision: "", goals: goals, metricLinks: links)
}

func valueTactic(_ title: String, unit: String, mode: ValueMode, target: Double?, _ schedule: Schedule = .daily) -> TacticDraft {
    TacticDraft(title: title, kind: .value, unit: unit, valueMode: mode, schedule: schedule, target: target)
}

/// One cycle with one goal holding `tactics`, tracked from `tracking` (default: cycle start).
@MainActor
func makeCycle(_ store: CycleStore, start: String = "2026-10-12", tracking: String? = nil,
               tactics: [TacticDraft]) throws -> (cycle: Cycle, goal: Goal, tactics: [Tactic]) {
    let cycle = try store.createCycle(
        CycleDraft(start: day(start), vision: "V", threeYearVision: "",
                   goals: [GoalDraft(title: "Ziel", metrics: [countMetric()], tactics: tactics)]),
        trackingStart: day(tracking ?? start), enforceOnboardingLimits: false)
    let goal = try store.goals(of: cycle)[0]
    return (cycle, goal, try store.tactics(of: goal))
}
