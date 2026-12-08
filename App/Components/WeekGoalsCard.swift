import SwiftData
import SwiftUI
import ZieleCore

/// "Wochenziele" of a week: Hauptziele (goal style) and weitere Ziele, tickable.
struct WeekGoalsCard: View {
    let cycle: Cycle
    let plan: WeekPlan
    var editable = true

    @Environment(\.cycleStore) private var cycles

    var body: some View {
        let all = plan.mainGoals + plan.extraGoals
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Wochenziele", trailing: "\(all.filter(\.done).count) / \(all.count)")
            ForEach(plan.mainGoals) { item in row(item, style: .goal) }
            ForEach(plan.extraGoals) { item in row(item, style: .body) }
        }
        .surfaceCard()
    }

    private func row(_ item: PlanItem, style: ZStyle) -> some View {
        HStack(alignment: .firstTextBaseline) {
            CheckRow(text: item.text, done: Binding(
                get: { item.done },
                set: { try? cycles?.setWeekGoalDone($0, itemID: item.id, cycle: cycle, week: plan.week) }),
                style: style, enabled: editable)
            if let caption = tacticProgress(item) {
                Text(caption).zText(.number).foregroundStyle(Color.zTextMuted)
            }
        }
    }

    /// "4 / 7" for a goal picked from a tactic: done days vs. the week's Soll.
    private func tacticProgress(_ item: PlanItem) -> String? {
        guard let uid = item.tacticID, let cycles, let tactic = try? cycles.tactic(uid: uid) else { return nil }
        let window = cycles.calendar(for: cycle).window(week: plan.week)
        let active = window.days.filter { cycles.isActive(tactic, on: $0) }
        let done = active.filter { (try? cycles.isDone(tactic, on: $0)) == true }.count
        let soll: Int
        switch cycles.period(of: tactic, on: active.last ?? cycles.today)?.schedule.kind ?? .daily {
        case .daily: soll = active.count
        case .perWeek: soll = cycles.period(of: tactic, on: active.last ?? cycles.today)?.schedule.timesPerWeek ?? 1
        case .once: soll = 1
        }
        return "\(min(done, soll)) / \(soll)"
    }
}
