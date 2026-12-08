import SwiftUI

/// A tappable row with checkbox; done items are muted and struck through.
struct CheckRow: View {
    let text: String
    @Binding var done: Bool
    var caption: String? = nil
    var style: ZStyle = .body
    var enabled: Bool = true
    /// false for selection lists (e.g. "auf morgen schieben"), where checked doesn't mean erledigt.
    var strikesWhenDone: Bool = true
    var accessibilityStates = ("erledigt", "offen")

    var body: some View {
        let finished = done && strikesWhenDone
        Button {
            // Bindings over PlanItem snapshots read back the old value, so use the new one directly.
            let checked = !done
            done = checked
            checked ? CheckFeedback.checked() : CheckFeedback.unchecked()
        } label: {
            HStack(alignment: .center, spacing: 14) {
                Checkbox(checked: done)
                Text(text)
                    .zText(style)
                    .foregroundStyle(finished ? Color.zTextMuted : Color.zText)
                    .strikethrough(finished, color: Color.zTextMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                if let caption {
                    Text(caption).zText(.label).foregroundStyle(Color.zTextMuted)
                }
            }
            .frame(minHeight: Metrics.touchMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityValue(done ? accessibilityStates.0 : accessibilityStates.1)
        .accessibilityAddTraits(.isToggle)
    }
}

/// CheckRow with the mockup's bottom divider and vertical padding.
struct ListCheckRow: View {
    let text: String
    @Binding var done: Bool
    var enabled: Bool = true

    var body: some View {
        CheckRow(text: text, done: $done, enabled: enabled)
            .padding(.vertical, 4)
            .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
    }
}

#Preview {
    @Previewable @State var a = false
    @Previewable @State var b = true
    VStack {
        ListCheckRow(text: "Probetraining im Gym buchen", done: $a)
        ListCheckRow(text: "2 Test-Reels drehen", done: $b)
    }
    .padding(24)
}
