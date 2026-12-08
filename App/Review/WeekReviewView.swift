import SwiftData
import SwiftUI
import ZieleCore

/// Wochenreview: automatic numbers, week goals reached?, hints, two questions, then plan.
struct WeekReviewView: View {
    let cycle: Cycle
    let week: Int
    let onShowTactics: () -> Void
    /// Called with the week to plan next, or nil to go back.
    var onBack: () -> Void = {}
    let onDone: (Int?) -> Void

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dayStore) private var days
    @Query private var weekPlans: [WeekPlan]
    @State private var good = ""
    @State private var improve = ""
    @State private var loaded = false
    @State private var habitGoal: GoalTarget?
    @State private var sharing = false

    var body: some View {
        ScrollView {
            if let cycles, let days { content(cycles: cycles, days: days).screenPadding() }
        }
        .scrollDismissesKeyboard(.interactively)
        .statusBarBackground()
        .background(Color.zBg)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: load)
        .sheet(item: $habitGoal) { target in
            TacticEditorSheet(cycle: cycle, goal: target.goal, tactic: nil)
        }
        .sheet(isPresented: $sharing) { ShareCardSheet(cycle: cycle, week: week) }
    }

    @ViewBuilder
    private func content(cycles: CycleStore, days: DayStore) -> some View {
        let summary = try? WeekReview.summary(cycle: cycle, week: week, days: days, cycles: cycles)
        let plan = weekPlans.first { $0.cycleUID == cycle.uid && $0.week == week }
        let agenda = try? cycles.agenda(cycle)
        let nextWeek = agenda?.reviewWeek == week ? agenda?.planWeek : nil

        VStack(alignment: .leading, spacing: 0) {
            (Text("Zyklus \(cycle.number) / ").foregroundStyle(Color.zTextMuted) + Text("Wochenreview").foregroundStyle(Color.zText))
                .zText(.breadcrumb)
            Text("Woche \(week)").zText(.h1).foregroundStyle(Color.zText).padding(.top, 20).accessibilityAddTraits(.isHeader)

            HStack(spacing: 10) {
                tile(summary?.score.map { "\($0) %" } ?? "—", summary?.won == true ? "Woche gewonnen" : "Score · Ziel ≥ 85 %")
                tile("\(summary?.daysPlanned ?? 0) / 7", "Tage geplant")
                tile("\(summary?.mainsDone ?? 0) / \(summary?.mainsPlanned ?? 0)", "Hauptziele")
            }
            .padding(.top, 18)
            Button("Als Karte teilen") { sharing = true }
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)

            if let scores = try? cycles.cycleScores(cycle: cycle) {
                ScoreHistoryChart(weekTotals: scores.weekTotals, currentWeek: min(cycles.calendar(for: cycle).week(of: cycles.today) ?? 0, cycles.cycleWeeks)).padding(.top, 18)
            }

            if let lines = summary?.perTactic, !lines.isEmpty {
                SectionLabel("Taktiken").padding(.top, 24)
                ForEach(lines, id: \.tacticUID) { line in
                    HStack {
                        Text(line.title).zText(.body).foregroundStyle(Color.zText)
                        Spacer()
                        Text(line.percent.map { "\($0) %" } ?? "—").zText(.number).foregroundStyle(Color.zText)
                    }
                    .frame(minHeight: Metrics.touchMin)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                    .accessibilityElement(children: .combine)
                }
            }

            if let plan, plan.startedAt != nil {
                WeekGoalsCard(cycle: cycle, plan: plan).padding(.top, 24)
            }

            hints(cycles: cycles).padding(.top, 16)

            question("01 · Was war gut?", text: $good).padding(.top, 24)
            question("02 · Was optimiere ich?", text: $improve)

            PrimaryButton(nextWeek.map { "Woche \($0) planen" } ?? "Rückblick speichern") {
                try? cycles.saveWeekReview(cycle, week: week, good: good, improve: improve)
                onDone(nextWeek)
            }
            .padding(.top, 28)
            Button("Zurück", action: onBack)
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                .padding(.top, 8)
        }
    }

    @ViewBuilder
    private func hints(cycles: CycleStore) -> some View {
        VStack(spacing: 12) {
            if let goal = try? WeekReview.newHabitHint(cycle: cycle, week: week, cycles: cycles) {
                hint("Zeit für eine neue Gewohnheit?",
                     "Alle Gewohnheiten lagen 4 Wochen lang über 80 %.", button: "+ Gewohnheit") {
                    habitGoal = GoalTarget(goal: goal)
                }
            }
            if (try? WeekReview.reduceHint(cycle: cycle, week: week, cycles: cycles)) == true {
                hint("Weniger ist mehr", "Zwei Wochen unter 65 %. Taktiken reduzieren?", button: "Taktiken ansehen",
                     action: onShowTactics)
            }
        }
    }

    private func hint(_ title: String, _ text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).zText(.goal).foregroundStyle(Color.zText)
            Text(text).zText(.body).foregroundStyle(Color.zTextSecondary)
            Button(button, action: action)
                .zText(.body).foregroundStyle(Color.zText)
                .frame(minHeight: Metrics.touchMin)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).zText(.stat).foregroundStyle(Color.zText).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .overlay { RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Color.zBorder, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private func question(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(label)
            TextField("", text: text, prompt: Text("…").foregroundStyle(Color.zPlaceholder), axis: .vertical)
                .lineLimit(2...)
                .zText(.bodyLarge).foregroundStyle(Color.zText)
                .accessibilityLabel(label)
        }
        .padding(.vertical, 16)
        .overlay(alignment: .top) { Rectangle().fill(Color.zBorder).frame(height: 1) }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let plan = try? cycles?.weekPlan(cycle, week: week) {
            good = plan.good
            improve = plan.improve
        }
    }
}
