import SwiftData
import SwiftUI
import ZieleCore

/// Ziele tab (mockup ziele-tab.html): vision, goals with metrics and Soll, score history.
struct GoalsTab: View {
    @Environment(\.cycleStore) private var cycles
    @Query(sort: \Cycle.number, order: .reverse) private var allCycles: [Cycle]
    @Query private var goals: [Goal]
    @Query private var logs: [TacticLog]
    @State private var editingGoal: GoalTarget?
    @State private var editingVision = false

    var body: some View {
        ScrollView {
            if let cycle = allCycles.first, let cycles {
                content(cycle: cycle, cycles: cycles)
                    .id("\(logs.count)-\(goals.map(\.metrics.count).reduce(0, +))-\(goals.map(\.title).joined())")
                    .screenPadding()
            }
        }
        .statusBarBackground()
        .background(Color.zBg)
        .sheet(item: $editingGoal) { target in
            if let cycle = allCycles.first { GoalEditorSheet(cycle: cycle, goal: target.goal) }
        }
        .sheet(isPresented: $editingVision) {
            if let cycle = allCycles.first { VisionEditorSheet(cycle: cycle) }
        }
    }

    @ViewBuilder
    private func content(cycle: Cycle, cycles: CycleStore) -> some View {
        let cal = cycles.calendar(for: cycle)
        let state = cal.state(on: cycles.today)
        let week = cal.week(of: cycles.today)
        let scores = try? cycles.cycleScores(cycle: cycle)
        let cycleGoals = (try? cycles.goals(of: cycle)) ?? []

        VStack(alignment: .leading, spacing: 0) {
            (Text("Zyklus \(cycle.number) / ").foregroundStyle(Color.zTextMuted) + Text("Ziele").foregroundStyle(Color.zText))
                .zText(.breadcrumb)
            Text(title(state: state, week: week, start: cal.start))
                .zText(.h1).foregroundStyle(Color.zText).padding(.top, 20).accessibilityAddTraits(.isHeader)
            Text("\(cal.start.dayMonth) – \(cal.lastDay.full)" + (state == .active ? " · Tag \(cal.dayIndex(cycles.today)) / \(cal.days)" : ""))
                .zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 6)

            if state == .week13 {
                Text("Woche 13 – Pause und Rückblick").zText(.body).foregroundStyle(Color.zTextSecondary).padding(.top, 12)
            }

            visionCard(cycle).padding(.top, 20)

            ForEach(cycleGoals, id: \.uid) { goal in
                goalSection(goal, cycle: cycle, cycles: cycles).padding(.top, 24)
            }

            if cycleGoals.count < CycleLimits.goals {
                PrimaryButton("+ Ziel", variant: .outlined) { editingGoal = GoalTarget(goal: nil) }.padding(.top, 24)
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("Score-Verlauf", trailing: scores?.average.map { "Ø \($0) %" })
                ScoreHistoryChart(weekTotals: scores?.weekTotals ?? Array(repeating: nil, count: cal.weeks),
                                  currentWeek: min(week ?? 0, cal.weeks))
            }
            .padding(.top, 28)
        }
    }

    private func title(state: CycleState, week: Int?, start: DayKey) -> String {
        switch state {
        case .planned: "Startet am \(start.weekdayShort) \(start.dayMonth)"
        case .active: "Woche \(week ?? 1) von 12"
        case .week13: "Woche 13"
        case .ended: "Zyklus beendet"
        }
    }

    private func visionCard(_ cycle: Cycle) -> some View {
        Button { editingVision = true } label: {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Vision", trailing: "bearbeiten")
                Text(cycle.vision.isEmpty ? "Noch keine Vision." : cycle.vision)
                    .zText(.bodyLarge).foregroundStyle(Color.zTextSecondary)
                    .multilineTextAlignment(.leading)
                if !cycle.threeYearVision.isEmpty {
                    Text("In 3 Jahren: " + cycle.threeYearVision).zText(.body).foregroundStyle(Color.zTextMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .surfaceCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Vision bearbeiten")
    }

    private func goalSection(_ goal: Goal, cycle: Cycle, cycles: CycleStore) -> some View {
        // A goal without Kennzahlen has nothing to be on track with.
        let status = goal.metrics.isEmpty ? nil : try? cycles.status(of: goal, cycle: cycle)
        return VStack(alignment: .leading, spacing: 0) {
            Button { editingGoal = GoalTarget(goal: goal) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(String(format: "%02d", goal.order), trailing: status?.label)
                    Text(goal.title).zText(.goal).foregroundStyle(Color.zText).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Ziel bearbeiten")
            ForEach(goal.metrics) { metric in
                MetricRow(metric: metric, goal: goal, cycle: cycle,
                          status: (try? cycles.status(of: metric, in: goal, cycle: cycle))
                              ?? MetricStatus(current: nil, progress: 0, met: false, expectedToday: nil))
                    .padding(.top, 12)
            }
        }
    }
}

struct GoalTarget: Identifiable {
    let id = UUID()
    let goal: Goal?
}
