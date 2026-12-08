import SwiftData
import SwiftUI
import ZieleCore

/// "TAKTIKEN HEUTE" on Heute: tick check tactics, tap value tactics to enter a value.
struct TacticsTodayBlock: View {
    let day: DayKey
    let cycle: Cycle
    let readOnly: Bool

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dayStore) private var days
    @Query private var logs: [TacticLog]   // re-renders after every entry
    @State private var valueTactic: Tactic?

    var body: some View {
        // Reading the query re-renders the block after every entry (identity stays, so check marks can pop).
        let _ = logs.count
        let tactics = (try? cycles?.tacticsDue(on: day, cycle: cycle)) ?? []
        let doneCount = tactics.filter { isDone($0) }.count
        if !tactics.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("Taktiken heute", trailing: "\(doneCount) / \(tactics.count)")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(tactics, id: \.uid) { tactic in
                        card(tactic, all: tactics)
                    }
                }
            }
            .sheet(item: $valueTactic) { tactic in
                ValueEntrySheet(tactic: tactic, day: day)
                    .presentationDetents([.height(320)])
            }
        }
    }

    @ViewBuilder private func card(_ tactic: Tactic, all tactics: [Tactic]) -> some View {
        Button {
            guard !readOnly, let cycles, let days else { return }
            if tactic.kind == .value {
                valueTactic = tactic
            } else {
                let done = !isDone(tactic)
                try? CompletionSync.setTactic(done, tactic: tactic, on: day, days: days, cycles: cycles)
                // The last open tactic of today gets the success haptic and the chord.
                done ? CheckFeedback.checked(allDoneToday: day == cycles.today && tactics.allSatisfy(isDone))
                     : CheckFeedback.unchecked()
            }
        } label: {
            Group {
                if tactic.kind == .check {
                    HStack(spacing: 10) {
                        Checkbox(checked: isDone(tactic))
                        Text(tactic.title).zText(.body).foregroundStyle(Color.zText)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                } else {
                    valueCard(tactic)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: Metrics.touchMin + 12, alignment: .leading)
            .background(Color.zSurface, in: RoundedRectangle(cornerRadius: Metrics.radiusCard))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(readOnly)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tactic.title)
        .accessibilityValue(accessibilityValue(tactic))
        .accessibilityAddTraits(tactic.kind == .check ? .isToggle : .isButton)
    }

    private func valueCard(_ tactic: Tactic) -> some View {
        let value = (try? cycles?.log(tactic, on: day))??.value
        let target = cycles?.period(of: tactic, on: day)?.target
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(tactic.title).zText(.body).foregroundStyle(Color.zText)
                Spacer(minLength: 4)
                Text(NumberText.value(value, target: target, unit: tactic.unit))
                    .zText(.number).foregroundStyle(Color.zText)
            }
            if let target, target > 0 {
                ProgressLine(fraction: (value ?? 0) / target)
            }
        }
    }

    private func isDone(_ tactic: Tactic) -> Bool {
        (try? cycles?.isDone(tactic, on: day)) ?? false
    }

    private func accessibilityValue(_ tactic: Tactic) -> String {
        if tactic.kind == .check { return isDone(tactic) ? "erledigt" : "offen" }
        let value = (try? cycles?.log(tactic, on: day))??.value
        return NumberText.value(value, target: cycles?.period(of: tactic, on: day)?.target, unit: tactic.unit)
    }
}
