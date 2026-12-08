import SwiftData
import SwiftUI
import ZieleCore

/// Woche 13: the cycle's results, three questions, then plan the next cycle.
struct CycleReviewView: View {
    let cycle: Cycle
    /// Start of the follow-up cycle when it is already planned.
    var nextStart: DayKey?
    var onPlanNext: () -> Void = {}

    @Environment(\.cycleStore) private var cycles
    @State private var good = ""
    @State private var blocked = ""
    @State private var takeaway = ""
    @State private var loaded = false

    var body: some View {
        if let cycles { content(cycles) }
    }

    @ViewBuilder
    private func content(_ cycles: CycleStore) -> some View {
        let scores = try? cycles.cycleScores(cycle: cycle)
        let results = (try? cycles.cycleResults(cycle)) ?? []

        VStack(alignment: .leading, spacing: 0) {
            Text("Zyklus \(cycle.number) geschafft").zText(.h1).foregroundStyle(Color.zText)
                .padding(.top, 20).accessibilityAddTraits(.isHeader)
            Text("Woche 13 – Pause, Rückblick, feiern.").zText(.body).foregroundStyle(Color.zTextSecondary).padding(.top, 8)

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("Score-Verlauf", trailing: scores?.average.map { "Ø \($0) %" })
                ScoreHistoryChart(weekTotals: scores?.weekTotals ?? Array(repeating: nil, count: 12), currentWeek: 0)
            }
            .padding(.top, 24)

            ForEach(results.indices, id: \.self) { i in
                let result = results[i]
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(String(format: "%02d", i + 1), trailing: result.reached ? "erreicht" : "nicht erreicht")
                    Text(result.title).zText(.goal).foregroundStyle(Color.zText)
                    ForEach(result.metrics.indices, id: \.self) { m in
                        let r = result.metrics[m]
                        HStack {
                            Text(r.metric.title).zText(.body).foregroundStyle(Color.zText)
                            Spacer()
                            Text(["\(r.status.current.map(NumberText.string) ?? "–") / \(NumberText.string(r.metric.target))", r.metric.unit, r.status.met ? "✓" : ""]
                                .filter { !$0.isEmpty }.joined(separator: " "))
                                .zText(.number).foregroundStyle(Color.zText)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 20)
            }

            question("01 · Was war gut?", text: $good).padding(.top, 24)
            question("02 · Was hat gebremst?", text: $blocked)
            question("03 · Was nehme ich mit?", text: $takeaway)

            if let nextStart {
                PrimaryButton("Rückblick speichern") {
                    try? cycles.saveCycleReview(cycle, good: good, blocked: blocked, takeaway: takeaway)
                }
                .padding(.top, 28)
                Text("Zyklus \(cycle.number + 1) startet am Mo \(nextStart.dayMonth)")
                    .zText(.body).foregroundStyle(Color.zTextSecondary)
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                    .padding(.top, 8)
            } else {
                PrimaryButton("Neuen Zyklus planen") {
                    try? cycles.saveCycleReview(cycle, good: good, blocked: blocked, takeaway: takeaway)
                    onPlanNext()
                }
                .padding(.top, 28)
                Button("Nur speichern") {
                    try? cycles.saveCycleReview(cycle, good: good, blocked: blocked, takeaway: takeaway)
                }
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                .padding(.top, 8)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            good = cycle.reviewGood
            blocked = cycle.reviewBlocked
            takeaway = cycle.reviewTakeaway
        }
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
}
