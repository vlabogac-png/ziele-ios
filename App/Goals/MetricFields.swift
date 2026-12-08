import SwiftUI
import ZieleCore

struct TacticOption: Identifiable, Hashable {
    let id: UUID
    let title: String
}

/// Edit one Kennzahl. Reused by the goal editor and onboarding.
struct MetricFields: View {
    @Binding var metric: Metric
    let tacticOptions: [TacticOption]
    var onRemove: (() -> Void)? = nil

    @State private var startText = ""
    @State private var targetText = ""
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                textField("Kennzahl", text: $metric.title, prompt: "Gewicht")
                textField("Einheit", text: $metric.unit, prompt: "kg").frame(width: 90)
            }
            HStack(spacing: 12) {
                numberField("Start", text: $startText, prompt: "73,5") { metric.start = NumberText.parse($0) }
                numberField("Ziel", text: $targetText, prompt: "76") { metric.target = NumberText.parse($0) ?? metric.target }
            }
            Picker("Richtung", selection: $metric.direction) {
                Text("mindestens").tag(MetricDirection.atLeast)
                Text("höchstens").tag(MetricDirection.atMost)
            }
            .pickerStyle(.segmented)
            Picker("Quelle", selection: $metric.source) {
                Text("von Hand").tag(MetricSourceKind.manual)
                Text("zählt eine Taktik").tag(MetricSourceKind.count)
                Text("letzter Wert einer Taktik").tag(MetricSourceKind.latestValue)
                Text("Ø der Taktiken").tag(MetricSourceKind.goalAverage)
            }
            .pickerStyle(.menu)
            .tint(Color.zText)
            .frame(minHeight: Metrics.touchMin)
            if (metric.source == .count || metric.source == .latestValue) && !tacticOptions.isEmpty {
                Picker("Taktik", selection: $metric.tacticUID) {
                    Text("Taktik wählen").tag(UUID?.none)
                    ForEach(tacticOptions) { Text($0.title).tag(Optional($0.id)) }
                }
                .pickerStyle(.menu)
                .tint(Color.zText)
                .frame(minHeight: Metrics.touchMin)
            }
            if let onRemove {
                Button("Kennzahl entfernen", action: onRemove)
                    .zText(.body).foregroundStyle(Color.zTextSecondary).frame(minHeight: Metrics.touchMin)
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            startText = metric.start.map(NumberText.string) ?? ""
            targetText = NumberText.string(metric.target)
        }
    }

    private func textField(_ label: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionLabel(label)
            TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color.zPlaceholder))
                .zText(.body).foregroundStyle(Color.zText)
                .frame(minHeight: Metrics.touchMin)
                .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
        }
    }

    private func numberField(_ label: String, text: Binding<String>, prompt: String, onChange: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionLabel(label)
            TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color.zPlaceholder))
                .keyboardType(.decimalPad)
                .zText(.body).foregroundStyle(Color.zText)
                .frame(minHeight: Metrics.touchMin)
                .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                .onChange(of: text.wrappedValue) { _, value in onChange(value) }
        }
    }
}

extension Metric {
    static var empty: Metric {
        Metric(title: "", unit: "", start: 0, target: 1, direction: .atLeast, source: .manual)
    }
}
