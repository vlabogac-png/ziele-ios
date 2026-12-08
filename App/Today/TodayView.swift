import SwiftUI
import ZieleCore

/// Heute: work through a started day. Also used to catch up on earlier days of the week.
struct TodayView<Strip: View>: View {
    let store: DayStore
    let day: DayKey
    let today: DayKey
    let plan: DayPlan
    let reflection: DayReflection?
    let weekLabel: String
    var dayLabel: String? = nil
    var cycle: Cycle? = nil
    let readOnly: Bool
    let strip: Strip
    let onReflect: () -> Void
    let onEdit: () -> Void
    let onSettings: () -> Void
    @Environment(\.cycleStore) private var cycles

    var body: some View {
        let summary = DaySummary(plan)
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(trail: "Woche \(weekLabel)", current: day == today ? "Heute" : day.weekdayLong,
                         title: day.shortWithWeekday, meta: dayLabel, onSettings: onSettings)
            strip.padding(.top, 16)

            HStack(spacing: 12) {
                ProgressLine(fraction: summary.total == 0 ? 0 : Double(summary.done) / Double(summary.total))
                Text("\(summary.done) / \(summary.total)").zText(.number).foregroundStyle(Color.zText)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(summary.done) von \(summary.total) erledigt")
            .padding(.top, 14)

            if let cycle, let cycles, let week = cycles.calendar(for: cycle).week(of: day), week <= cycles.cycleWeeks,
               let weekPlan = try? cycles.weekPlan(cycle, week: week), weekPlan.startedAt != nil {
                WeekGoalsCard(cycle: cycle, plan: weekPlan, editable: !readOnly).padding(.top, 20)
            }

            if let main = plan.main {
                mainCard(main).padding(.top, 24)
            }

            if !plan.secondary.isEmpty {
                SectionLabel("Ziele").padding(.top, 22)
                ForEach(plan.secondary) { item in
                    ListCheckRow(text: item.text, done: binding(item), enabled: !readOnly)
                }
            }

            if !plan.todos.isEmpty {
                SectionLabel("To-dos").padding(.top, 22)
                ForEach(plan.todos) { item in
                    ListCheckRow(text: item.text, done: binding(item), enabled: !readOnly)
                }
            }

            if let cycle {
                TacticsTodayBlock(day: day, cycle: cycle, readOnly: readOnly)
                    .padding(.top, 26)
            }

            if !readOnly {
                PrimaryButton(buttonTitle, variant: .outlined, action: onReflect)
                    .padding(.top, 26)
                Button("Plan bearbeiten", action: onEdit)
                    .font(.custom("Inter-Medium", size: 14, relativeTo: .body))
                    .foregroundStyle(Color.zTextSecondary)
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                    .padding(.top, 10)
            }
        }
    }

    private var buttonTitle: String {
        if reflection?.closedAt != nil { return "Reflexion bearbeiten" }
        return day == today ? "Abend reflektieren" : "Tag abschließen"
    }

    private func mainCard(_ main: PlanItem) -> some View {
        Button {
            setDone(!main.done, itemID: main.id)
            main.done ? CheckFeedback.unchecked() : CheckFeedback.checked()
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Checkbox(checked: main.done).padding(.top, 2)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Hauptziel").zText(.label).foregroundStyle(Color.zTextMuted)
                    Text(main.text)
                        .zText(.goal)
                        .foregroundStyle(Color.zText)
                        .strikethrough(main.done, color: Color.zText)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(readOnly)
        .padding(.vertical, 2)
        .outlinedCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hauptziel: \(main.text)")
        .accessibilityValue(main.done ? "erledigt" : "offen")
        .accessibilityAddTraits(.isToggle)
    }

    private func binding(_ item: PlanItem) -> Binding<Bool> {
        Binding(
            get: { item.done },
            set: { setDone($0, itemID: item.id) })
    }

    /// Plan items picked from a tactic tick that tactic too.
    private func setDone(_ done: Bool, itemID: UUID) {
        if let cycles {
            try? CompletionSync.setPlanItem(done, itemID: itemID, on: day, days: store, cycles: cycles)
        } else {
            try? store.setDone(done, itemID: itemID, on: day)
        }
    }
}
