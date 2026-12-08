import SwiftData
import SwiftUI
import ZieleCore

/// Woche planen: cycle at a glance, last review's note, this week's tactics, 3 Hauptziele + weitere Ziele.
struct WeekPlanView: View {
    let cycle: Cycle
    let week: Int
    var onBack: () -> Void = {}
    let onDone: () -> Void

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dayStore) private var days
    @Environment(\.reminders) private var reminders
    @State private var main: [PlanItem] = (0..<WeekLimits.mainGoals).map { _ in PlanItem(text: "") }
    @State private var extra: [PlanItem] = (0..<WeekLimits.extraGoals).map { _ in PlanItem(text: "") }
    @State private var picking: PickTarget?
    @State private var editing: EditorTarget?
    @State private var loaded = false
    @State private var error: String?

    private struct PickTarget: Identifiable { let id = UUID(); let main: Bool; let index: Int }

    var body: some View {
        ScrollView {
            if let cycles { content(cycles: cycles).screenPadding() }
        }
        .scrollDismissesKeyboard(.interactively)
        .statusBarBackground()
        .background(Color.zBg)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: load)
        .sheet(item: $picking) { target in
            weekTacticPicker { tactic in
                if target.main {
                    main[target.index].text = tactic.title
                    main[target.index].tacticID = tactic.uid
                } else {
                    extra[target.index].text = tactic.title
                    extra[target.index].tacticID = tactic.uid
                }
            }
            .presentationDetents([.medium])
        }
        .sheet(item: $editing) { target in
            TacticEditorSheet(cycle: cycle, goal: target.goal, tactic: target.tactic)
        }
        .alert("Nicht möglich", isPresented: .constant(error != nil)) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }

    @ViewBuilder
    private func content(cycles: CycleStore) -> some View {
        let window = cycles.calendar(for: cycle).window(week: week)
        let goals = (try? cycles.goals(of: cycle)) ?? []
        let lastImprove = week > 1 ? (try? cycles.weekPlan(cycle, week: week - 1))??.improve : nil

        VStack(alignment: .leading, spacing: 0) {
            (Text("Zyklus \(cycle.number) / ").foregroundStyle(Color.zTextMuted) + Text("Woche planen").foregroundStyle(Color.zText))
                .zText(.breadcrumb)
            Text("Woche \(week)").zText(.h1).foregroundStyle(Color.zText).padding(.top, 20).accessibilityAddTraits(.isHeader)
            Text("\(window.label)").zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 6)

            VStack(alignment: .leading, spacing: 8) {
                SectionLabel("Blick auf den Zyklus")
                ForEach(goals, id: \.uid) { goal in
                    HStack {
                        Text(goal.title).zText(.body).foregroundStyle(Color.zText)
                        Spacer()
                        Text(metricText(goal, cycles: cycles)).zText(.number).foregroundStyle(Color.zTextSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .surfaceCard()
            .padding(.top, 20)

            if let lastImprove, !lastImprove.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("Aus dem Rückblick")
                    Text(lastImprove).zText(.body).foregroundStyle(Color.zTextSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .surfaceCard()
                .padding(.top, 12)
            }

            SectionLabel("Taktiken dieser Woche").padding(.top, 24)
            ForEach(goals, id: \.uid) { goal in
                ForEach(((try? cycles.tactics(of: goal)) ?? []).filter { t in window.days.contains { cycles.isActive(t, on: $0) } }, id: \.uid) { t in
                    Button { editing = EditorTarget(goal: goal, tactic: t) } label: {
                        HStack {
                            Text(t.title).zText(.body).foregroundStyle(Color.zText)
                            Spacer()
                            Text(sollText(t, window: window, cycles: cycles)).zText(.number).foregroundStyle(Color.zTextMuted)
                        }
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                }
            }

            SectionLabel("01–03 · Hauptziele", trailing: "Muss").padding(.top, 26)
            ForEach(main.indices, id: \.self) { i in
                PlanField(prefix: String(format: "%02d", i + 1), placeholder: "Hauptziel", text: $main[i].text,
                          style: .goal, accessibilityLabel: "Hauptziel \(i + 1)",
                          trailing: AnyView(TacticChip(title: title(main[i].tacticID, cycles: cycles)) { picking = PickTarget(main: true, index: i) }))
            }
            SectionLabel("Weitere Ziele", trailing: "Optional").padding(.top, 26)
            ForEach(extra.indices, id: \.self) { i in
                PlanField(prefix: "–", placeholder: "Weiteres Ziel", text: $extra[i].text,
                          accessibilityLabel: "Weiteres Ziel \(i + 1)",
                          trailing: AnyView(TacticChip(title: title(extra[i].tacticID, cycles: cycles)) { picking = PickTarget(main: false, index: i) }))
            }

            let started = (try? cycles.weekPlan(cycle, week: week))??.startedAt != nil
            PrimaryButton(started ? "Speichern" : "Woche starten", enabled: main.contains { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }) {
                do {
                    try cycles.saveWeekGoals(cycle, week: week, main: main, extra: extra)
                    if let days { Task { await reminders?.sync(store: days) } }
                    onDone()
                } catch {
                    self.error = (error as? CycleError)?.message ?? error.localizedDescription
                }
            }
            .padding(.top, 32)
            Button("Zurück", action: onBack)
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                .padding(.top, 8)
        }
    }

    private func weekTacticPicker(onPick: @escaping (Tactic) -> Void) -> some View {
        let tactics = ((try? cycles?.allTactics(of: cycle)) ?? []) ?? []
        return VStack(alignment: .leading, spacing: 0) {
            Text("Aus Taktik übernehmen").zText(.goal).foregroundStyle(Color.zText).padding(.vertical, 12)
            ForEach(tactics, id: \.uid) { t in
                Button { onPick(t); picking = nil } label: {
                    Text(t.title).zText(.body).foregroundStyle(Color.zText)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
            }
            Spacer()
        }
        .padding(Metrics.screenX)
        .background(Color.zBg)
    }

    private func metricText(_ goal: Goal, cycles: CycleStore) -> String {
        guard let metric = goal.metrics.first, let status = try? cycles.status(of: metric, in: goal, cycle: cycle) else { return "" }
        return "\(status.current.map(NumberText.string) ?? "–") / \(NumberText.string(metric.target))" + (metric.unit.isEmpty ? "" : " \(metric.unit)")
    }

    private func sollText(_ t: Tactic, window: WeekWindow, cycles: CycleStore) -> String {
        guard let p = cycles.period(of: t, on: window.days.last { cycles.isActive(t, on: $0) } ?? window.days[0]) else { return "" }
        switch p.schedule.kind {
        case .daily: return "täglich"
        case .perWeek: return "\(p.schedule.timesPerWeek)× / Woche"
        case .once: return "einmalig"
        }
    }

    private func title(_ uid: UUID?, cycles: CycleStore) -> String? {
        uid.flatMap { try? cycles.tactic(uid: $0) }?.title
    }

    private func load() {
        guard !loaded, let plan = try? cycles?.weekPlan(cycle, week: week) else { loaded = true; return }
        loaded = true
        for (i, item) in plan.mainGoals.prefix(WeekLimits.mainGoals).enumerated() { main[i] = item }
        for (i, item) in plan.extraGoals.prefix(WeekLimits.extraGoals).enumerated() { extra[i] = item }
    }
}
