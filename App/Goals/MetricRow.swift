import SwiftUI
import ZieleCore

/// One Kennzahl: "Gewicht   75,0 / 76 kg", bar with Soll marker, caption.
struct MetricRow: View {
    let metric: Metric
    let goal: Goal
    let cycle: Cycle
    let status: MetricStatus

    @Environment(\.cycleStore) private var cycles
    @State private var entering = false
    @State private var text = ""

    var body: some View {
        Button {
            if metric.source == .manual { entering = true }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(metric.title + (metric.direction == .atMost ? " · höchstens" : ""))
                        .zText(.body).foregroundStyle(Color.zText)
                    Spacer()
                    Text(valueText).zText(.number).foregroundStyle(Color.zText)
                }
                bar.padding(.top, 6)
                if let caption {
                    Text(caption).font(ZStyle.label.font).foregroundStyle(Color.zTextMuted).padding(.top, 4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(metric.source == .manual)
        .accessibilityElement(children: .combine)
        .alert(metric.title, isPresented: $entering) {
            TextField("Wert", text: $text).keyboardType(.decimalPad)
            Button("Speichern") { saveManual() }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    private var bar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.zTrack).frame(height: Metrics.progressBar)
                Capsule().fill(Color.zFill).frame(width: geo.size.width * status.progress, height: Metrics.progressBar)
                if let marker = sollFraction {
                    Rectangle().fill(Color.zTextMuted)
                        .frame(width: 1.5, height: 11)
                        .offset(x: geo.size.width * marker - 0.75)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 11)
        .accessibilityHidden(true)
    }

    private var sollFraction: Double? {
        guard let expected = status.expectedToday else {
            return metric.source == .goalAverage ? min(max(metric.target / 100, 0), 1) : nil
        }
        let start = metric.start ?? 0
        guard metric.target != start else { return nil }
        return min(max((expected - start) / (metric.target - start), 0), 1)
    }

    private var valueText: String {
        let unit = metric.unit.isEmpty ? "" : " \(metric.unit)"
        let current = status.current.map(NumberText.string) ?? "–"
        let check = metric.direction == .atMost && status.met ? " ✓" : ""
        return "\(current) / \(NumberText.string(metric.target))\(unit)\(check)"
    }

    private var caption: String? {
        if metric.direction == .atMost { return "bleibt erfüllt, solange ≤ \(NumberText.string(metric.target)) \(metric.unit)" }
        if metric.source == .goalAverage { return "Ziel ≥ \(NumberText.string(metric.target)) %" }
        guard let expected = status.expectedToday else { return metric.source == .manual ? "antippen zum Eintragen" : nil }
        let soll = "Soll bis heute: \(NumberText.string(expected))"
        if metric.source == .latestValue, let start = metric.start {
            return "Start \(NumberText.string(start)) \(metric.unit) · \(soll)"
        }
        return soll
    }

    private func saveManual() {
        guard let value = NumberText.parse(text), let cycles else { return }
        var metrics = goal.metrics
        if let i = metrics.firstIndex(where: { $0.id == metric.id }) { metrics[i].manualValue = value }
        try? cycles.updateGoal(goal, title: goal.title, metrics: metrics)
        text = ""
    }
}
