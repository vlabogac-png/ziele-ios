import SwiftUI
import ZieleCore

/// Picks one of the tactics due on `day` for a Hauptziel/Ziel field in Tag planen.
struct TacticPicker: View {
    let day: DayKey
    let cycle: Cycle
    let onPick: (Tactic) -> Void

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let tactics = (try? cycles?.tacticsDue(on: day, cycle: cycle)) ?? []
        VStack(alignment: .leading, spacing: 0) {
            Text("Aus Taktik übernehmen").zText(.goal).foregroundStyle(Color.zText)
                .padding(.top, 12).padding(.bottom, 12)
            if tactics.isEmpty {
                Text("Heute ist keine Taktik fällig.").zText(.body).foregroundStyle(Color.zTextMuted)
            }
            ForEach(tactics, id: \.uid) { tactic in
                Button {
                    onPick(tactic)
                    dismiss()
                } label: {
                    Text(tactic.title).zText(.body).foregroundStyle(Color.zText)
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
}

/// Small chip "→ Taktik" / "→ 1 Post" next to a plan field.
struct TacticChip: View {
    let title: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("→ " + (title ?? "Taktik"))
                .zText(.number)
                .foregroundStyle(Color.zTextSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .overlay { RoundedRectangle(cornerRadius: Metrics.radiusChip).strokeBorder(Color.zChipBorder, lineWidth: 1) }
                .frame(minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title.map { "Verknüpft mit Taktik \($0)" } ?? "Aus Taktik übernehmen")
    }
}
