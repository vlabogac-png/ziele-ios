import SwiftUI
import ZieleCore

/// One page per goal: „Woran merkst du …?“ and „Was tust du dafür?“ (spec §5.3).
struct GoalPage: View {
    @Bindable var model: OnboardingModel
    let index: Int
    @State private var addingTactic = false
    @State private var tacticTitle = ""

    private var goal: OnboardingFlow.GoalChoice? { model.flow.goals.indices.contains(index) ? model.flow.goals[index] : nil }

    var body: some View {
        ScrollView {
            if let goal {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Ziel \(index + 1) von \(model.flow.goals.count)").zText(.label).foregroundStyle(Color.zTextMuted).padding(.top, 16)
                    Text(goal.title).zText(.h1).foregroundStyle(Color.zText)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 10).accessibilityAddTraits(.isHeader)

                    measure(goal)
                    tactics(goal)
                }
                .padding(.horizontal, Metrics.screenX)
                .padding(.bottom, 24)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .alert("Eigene Taktik", isPresented: $addingTactic) {
            TextField("z. B. 20 Min. laufen", text: $tacticTitle)
            Button("Hinzufügen") { model.addTactic(goal: index, title: tacticTitle); tacticTitle = "" }
            Button("Abbrechen", role: .cancel) { tacticTitle = "" }
        }
    }

    // MARK: Measure

    @ViewBuilder
    private func measure(_ goal: OnboardingFlow.GoalChoice) -> some View {
        Text("Woran merkst du, dass du es geschafft hast?").zText(.goal).foregroundStyle(Color.zText)
            .fixedSize(horizontal: false, vertical: true).padding(.top, 22)
        ForEach(Array(goal.metrics.enumerated()), id: \.offset) { i, metric in
            MetricRowEditor(metric: metric, removable: goal.metrics.count > 1,
                            onChange: { model.updateMetric($0, at: i, goal: index) },
                            onRemove: { model.removeMetric(at: i, goal: index) })
        }
        let open = goal.metricSuggestions.filter { s in !goal.metrics.contains(s) }
        if goal.metrics.count < CycleLimits.metricsPerGoal {
            SectionLabel(goal.metrics.isEmpty ? "Vorschläge" : "+ Weitere Kennzahl").padding(.top, 14)
            FlowLayout {
                ForEach(Array(open.enumerated()), id: \.offset) { _, s in
                    ChoiceChip(title: "+ \(NumberText.string(s.target)) \(s.unit)") { model.addMetric(s, goal: index) }
                }
                ChoiceChip(title: "+ Eigene") { model.addMetric(.init(target: 0, unit: ""), goal: index) }
            }
            .padding(.top, 4)
        }
        Button { model.setNotCountable(goal: index) } label: {
            (Text("Lässt sich nicht gut zählen? ").bold().foregroundStyle(Color.zText)
             + Text("Dann misst die App, an wie vielen Tagen du deine Taktiken schaffst. Geschafft bei ")
             + Text("80 %").bold().foregroundStyle(Color.zText) + Text("."))
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard)
                    .strokeBorder(goal.metrics.isEmpty ? Color.zBorderStrong : Color.zChipBorder,
                                  style: StrokeStyle(lineWidth: 1.5, dash: goal.metrics.isEmpty ? [] : [5, 4])))
        }
        .buttonStyle(.plain)
        .padding(.top, 14)
        .accessibilityAddTraits(goal.metrics.isEmpty ? .isSelected : [])
    }

    // MARK: Tactics

    @ViewBuilder
    private func tactics(_ goal: OnboardingFlow.GoalChoice) -> some View {
        Text("Was tust du dafür?").zText(.goal).foregroundStyle(Color.zText).padding(.top, 28)
        Text("Kreuz an, was du jede Woche machen willst. Den Rhythmus änderst du per Tipp.")
            .zText(.body).foregroundStyle(Color.zTextSecondary).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
        ForEach(Array(goal.tactics.enumerated()), id: \.offset) { i, tactic in
            HStack(spacing: 12) {
                Button { model.toggleTactic(goal: index, tactic: i) } label: {
                    HStack(spacing: 12) {
                        Checkbox(checked: tactic.selected)
                        Text(tactic.title).zText(.body).foregroundStyle(tactic.selected ? Color.zText : Color.zTextMuted)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                    }
                    .frame(minHeight: Metrics.touchMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tactic.selected ? .isSelected : [])
                Button { model.cycleRhythm(goal: index, tactic: i) } label: {
                    Text(rhythm(tactic.schedule)).zText(.number).foregroundStyle(Color.zText)
                        .padding(.horizontal, 10).frame(minHeight: 28)
                        .overlay(Capsule().strokeBorder(Color.zChipBorder, lineWidth: 1.5))
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(tactic.selected ? 1 : 0.4)
                .accessibilityLabel("Rhythmus \(rhythm(tactic.schedule)), ändern")
            }
            .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorder).frame(height: 1) }
        }
        Button { addingTactic = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.zTextSecondary)
                    .frame(width: 22, height: 22)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.zChipBorder, lineWidth: 1.5))
                Text("Eigene Taktik").zText(.body).foregroundStyle(Color.zTextSecondary)
                Spacer()
            }
            .frame(minHeight: Metrics.touchMin).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Text(model.flow.tacticHint).zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 10)
    }

    private func rhythm(_ s: Schedule) -> String {
        s.kind == .perWeek ? "\(s.timesPerWeek)× / Woche" : "täglich"
    }
}

/// „Am Ende: [Zahl] [Einheit]“ with optional ✕.
private struct MetricRowEditor: View {
    let metric: OnboardingFlow.MetricChoice
    let removable: Bool
    let onChange: (OnboardingFlow.MetricChoice) -> Void
    let onRemove: () -> Void
    @State private var number = ""
    @State private var unit = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("Am Ende:").zText(.body).foregroundStyle(Color.zTextSecondary)
            TextField("0", text: $number)
                .keyboardType(.decimalPad)
                .font(.custom("JetBrainsMono-Medium", size: 24, relativeTo: .title2))
                .multilineTextAlignment(.center)
                .frame(width: 96)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorderStrong).frame(height: 2).offset(y: 4) }
                .accessibilityLabel("Zielwert")
            TextField("Einheit", text: $unit)
                .font(.custom("Inter-Bold", size: 19, relativeTo: .title3))
                .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorderStrong).frame(height: 2).offset(y: 4) }
                .accessibilityLabel("Einheit")
            if removable {
                Button(action: onRemove) { Image(systemName: "xmark").frame(width: Metrics.touchMin, height: Metrics.touchMin) }
                    .foregroundStyle(Color.zTextMuted)
                    .accessibilityLabel("Kennzahl entfernen")
            }
        }
        .foregroundStyle(Color.zText)
        .frame(minHeight: 52)
        .padding(.top, 10)
        .onAppear { load(metric) }
        // Rows are identified by position: after a removal this row shows another metric.
        .onChange(of: metric) { _, new in
            if new != current { load(new) }
        }
        .onChange(of: number) { _, _ in push() }
        .onChange(of: unit) { _, _ in push() }
    }

    private var current: OnboardingFlow.MetricChoice {
        .init(target: NumberText.parse(number) ?? 0, unit: unit.trimmingCharacters(in: .whitespaces))
    }

    private func load(_ metric: OnboardingFlow.MetricChoice) {
        number = metric.target > 0 ? NumberText.string(metric.target) : ""
        unit = metric.unit
    }

    private func push() {
        onChange(current)
    }
}
