import SwiftData
import SwiftUI
import ZieleCore

/// Taktiken tab (mockup Variante A): weekly score, per-goal grid of tactics, add/edit.
struct TacticsTab: View {
    @Environment(\.cycleStore) private var cycles
    @Query(sort: \Cycle.number, order: .reverse) private var allCycles: [Cycle]
    @Query private var logs: [TacticLog]
    @Query private var tactics: [Tactic]
    @State private var week: Int?
    @State private var editing: EditorTarget?
    @State private var showInactive = false

    /// The cycle whose tactics are due today (spec §10.4); reads `allCycles` to refresh on changes.
    private var activeCycle: Cycle? {
        allCycles.isEmpty ? nil : (try? cycles?.activeCycle()) ?? allCycles.first
    }

    var body: some View {
        ScrollView {
            if let cycle = activeCycle, let cycles {
                content(cycle: cycle, cycles: cycles)
                    .screenPadding()
            }
        }
        .statusBarBackground()
        .background(Color.zBg)
        .sheet(item: $editing) { target in
            if let cycle = activeCycle {
                TacticEditorSheet(cycle: cycle, goal: target.goal, tactic: target.tactic)
            }
        }
    }

    @ViewBuilder
    private func content(cycle: Cycle, cycles: CycleStore) -> some View {
        let cal = cycles.calendar(for: cycle)
        // Week 0 is the Startphase: the days from tracking start up to the Sunday before Woche 1.
        let hasStartphase = cycles.trackingStart(of: cycle) < cal.start
        let current: Int = switch cycles.phase(of: cycle, on: cycles.today) {
        case .startphase: 0
        case .week(let w): min(max(w, 1), cal.weeks)
        default: cal.state(on: cycles.today) == .planned ? 1 : cal.weeks
        }
        let shown = week ?? current
        let window = shown == 0 ? WeekWindow.containing(cal.start.adding(days: -1, calendar: cycles.calendar), anchor: nil,
                                                        calendar: cycles.calendar)
                                : cal.window(week: shown)
        // The Startphase never counts for a score (spec §4).
        let weekScores = shown == 0 ? nil : try? cycles.weekScores(cycle: cycle, week: shown)
        let cycleScores = try? cycles.cycleScores(cycle: cycle)
        let showCells = shown == 0 || cal.state(on: cycles.today) != .planned
        let goals = (try? cycles.goals(of: cycle)) ?? []

        VStack(alignment: .leading, spacing: 0) {
            Text("Zyklus \(cycle.number) / ").foregroundStyle(Color.zTextMuted)
                + Text("Taktiken").foregroundStyle(Color.zText)
            HStack(alignment: .firstTextBaseline) {
                Text(shown == 0 ? "Startphase" : "Woche \(shown)").zText(.h1).foregroundStyle(Color.zText)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                weekButton("chevron.left", label: "Vorige Woche", enabled: shown > (hasStartphase ? 0 : 1)) { week = shown - 1 }
                weekButton("chevron.right", label: "Nächste Woche", enabled: shown < current) { week = shown + 1 }
            }
            .padding(.top, 20)

            HStack(spacing: 10) {
                tile(weekScores?.total.percent, shown == 0 ? "Score · zählt ab Woche 1" : "Score diese Woche")
                tile(cycleScores?.average, "Ø Zyklus · Ziel ≥ 85 %")
            }
            .padding(.top, 18)

            if !showCells {
                Text("Startet am \(cal.start.weekdayShort) \(cal.start.dayMonth). Bis dahin kannst du die Taktiken anpassen.")
                    .zText(.body).foregroundStyle(Color.zTextMuted).padding(.top, 14)
            } else {
                gridHeader.padding(.top, 14)
            }

            ForEach(goals, id: \.uid) { goal in
                let active = ((try? cycles.tactics(of: goal)) ?? []).filter { cycles.isActive($0, on: cycles.today) || cycles.isPlanned($0) }
                SectionLabel(String(format: "%02d · ", goal.order) + goal.title, trailing: metricText(goal, cycle: cycle, cycles: cycles))
                    .padding(.top, 16)
                ForEach(active, id: \.uid) { t in
                    // `version` re-renders the row after any tick or edit without replacing it, so cells can pop.
                    TacticGridRow(tactic: t, window: window, cycle: cycle, showCells: showCells,
                                  version: "\(logs.count)-\(tactics.count)-\(tactics.map(\.periods.count).reduce(0, +))",
                                  weekPercent: weekScores?.perTactic[t.uid]?.percent,
                                  cyclePercent: cycleScores?.perTactic[t.uid]?.percent,
                                  onEdit: { editing = EditorTarget(goal: goal, tactic: t) })
                }
            }

            PrimaryButton("+ Taktik", variant: .outlined) { editing = EditorTarget(goal: goals.first, tactic: nil) }
                .padding(.top, 26)

            inactiveSection(goals: goals, cycles: cycles)
        }
        .zText(.breadcrumb)
    }

    private var gridHeader: some View {
        HStack(spacing: 6) {
            Spacer()
            ForEach(["M", "D", "M", "D", "F", "S", "S"].indices, id: \.self) { i in
                Text(["M", "D", "M", "D", "F", "S", "S"][i]).frame(width: 18)
            }
            Text("WO").frame(width: 40, alignment: .trailing)
        }
        .zText(.label)
        .foregroundStyle(Color.zTextMuted)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func inactiveSection(goals: [Goal], cycles: CycleStore) -> some View {
        let inactive = goals.flatMap { goal in
            ((try? cycles.tactics(of: goal, includeEnded: true)) ?? [])
                .filter { !cycles.isActive($0, on: cycles.today) && !cycles.isPlanned($0) }
                .map { (goal, $0) }
        }
        if !inactive.isEmpty {
            Button {
                showInactive.toggle()
            } label: {
                HStack {
                    SectionLabel("Pausiert / beendet", trailing: "\(inactive.count)")
                    Image(systemName: showInactive ? "chevron.up" : "chevron.down").foregroundStyle(Color.zTextMuted)
                }
                .frame(minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 20)
            if showInactive {
                ForEach(inactive, id: \.1.uid) { goal, t in
                    Button { editing = EditorTarget(goal: goal, tactic: t) } label: {
                        HStack {
                            Text(t.title).zText(.body).foregroundStyle(Color.zTextSecondary)
                            Spacer()
                            Text(t.endedKey == nil ? "pausiert" : "beendet").zText(.number).foregroundStyle(Color.zTextMuted)
                        }
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                }
            }
        }
    }

    private func tile(_ percent: Int?, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(percent.map { "\($0) %" } ?? "—").zText(.stat).foregroundStyle(Color.zText)
            Text(label).zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .overlay { RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Color.zBorder, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private func weekButton(_ icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .foregroundStyle(enabled ? Color.zText : Color.zChipBorder)
                .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func metricText(_ goal: Goal, cycle: Cycle, cycles: CycleStore) -> String? {
        guard let metric = goal.metrics.first,
              let status = try? cycles.status(of: metric, in: goal, cycle: cycle),
              let current = status.current else { return nil }
        if metric.source == .count { return "\(NumberText.string(current)) / \(NumberText.string(metric.target))" }
        return NumberText.value(current, target: nil, unit: metric.unit)
    }
}

struct EditorTarget: Identifiable {
    let id = UUID()
    let goal: Goal?
    let tactic: Tactic?
}
