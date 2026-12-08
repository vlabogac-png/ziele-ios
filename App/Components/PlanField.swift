import SwiftUI

/// Text input row with a mono prefix ("02" or "–") and a bottom divider.
struct PlanField: View {
    let prefix: String
    let placeholder: String
    @Binding var text: String
    var style: ZStyle = .body
    var accessibilityLabel: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: 12) {
            Text(prefix)
                .zText(.number)
                .foregroundStyle(Color.zTextMuted)
                .frame(width: 18, alignment: .leading)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Color.zPlaceholder))
                .zText(style)
                .foregroundStyle(Color.zText)
                .accessibilityLabel(accessibilityLabel)
            if let trailing { trailing }
        }
        .frame(minHeight: Metrics.touchMin)
        .padding(.vertical, 2)
        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
    }
}

#Preview {
    @Previewable @State var text = ""
    PlanField(prefix: "02", placeholder: "Ziel", text: $text, accessibilityLabel: "Ziel 2").padding(24)
}
