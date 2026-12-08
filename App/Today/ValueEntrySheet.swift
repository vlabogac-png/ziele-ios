import SwiftUI
import ZieleCore

/// Number entry for a value tactic: "+ hinzufügen" for sums (Protein), one field for measurements (Gewicht).
struct ValueEntrySheet: View {
    let tactic: Tactic
    let day: DayKey

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var editTotal = false
    @FocusState private var focused: Bool

    private var current: Double? { (try? cycles?.log(tactic, on: day))??.value }
    private var adds: Bool { tactic.valueMode == .sum && !editTotal }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tactic.title).zText(.goal).foregroundStyle(Color.zText)
            if tactic.valueMode == .sum {
                HStack {
                    Text("Heute: " + NumberText.value(current, target: cycles?.period(of: tactic, on: day)?.target, unit: tactic.unit))
                        .zText(.number).foregroundStyle(Color.zTextMuted)
                    Spacer()
                    Button(editTotal ? "Hinzufügen" : "Gesamt ändern") {
                        editTotal.toggle()
                        text = editTotal ? current.map(NumberText.string) ?? "" : ""
                    }
                    .zText(.number).foregroundStyle(Color.zText)
                    .frame(minHeight: Metrics.touchMin)
                }
            }
            HStack(spacing: 8) {
                if adds { Text("+").zText(.stat).foregroundStyle(Color.zTextMuted) }
                TextField("", text: $text, prompt: Text(adds ? "hinzufügen" : "Wert").foregroundStyle(Color.zPlaceholder))
                    .keyboardType(.decimalPad)
                    .focused($focused)
                    .zText(.stat)
                    .foregroundStyle(Color.zText)
                    .accessibilityLabel(adds ? "Menge hinzufügen" : "Wert")
                if !tactic.unit.isEmpty { Text(tactic.unit).zText(.number).foregroundStyle(Color.zTextMuted) }
            }
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) { Divider().overlay(Color.zBorderStrong) }

            PrimaryButton("Speichern", enabled: NumberText.parse(text) != nil, action: save)
            HStack {
                Button("Abbrechen") { dismiss() }
                Spacer()
                if current != nil {
                    Button("Wert löschen") {
                        try? cycles?.setValueTotal(nil, tactic: tactic, on: day)
                        dismiss()
                    }
                }
            }
            .zText(.body)
            .foregroundStyle(Color.zTextSecondary)
            .frame(minHeight: Metrics.touchMin)
        }
        .padding(Metrics.screenX)
        .background(Color.zBg)
        .onAppear {
            if tactic.valueMode == .replace { text = current.map(NumberText.string) ?? "" }
            focused = true
        }
    }

    private func save() {
        guard let value = NumberText.parse(text), let cycles else { return }
        let wasDone = (try? cycles.isDone(tactic, on: day)) == true
        if adds {
            try? cycles.enterValue(value, tactic: tactic, on: day)
        } else {
            try? cycles.setValueTotal(value, tactic: tactic, on: day)
        }
        // Reaching the day's target feels like ticking it off.
        if !wasDone, (try? cycles.isDone(tactic, on: day)) == true { CheckFeedback.checked() }
        dismiss()
    }
}
