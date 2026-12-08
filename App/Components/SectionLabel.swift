import SwiftUI

/// Mono uppercase section label with optional right-aligned meta ("01 · HAUPTZIEL … MUSS").
struct SectionLabel: View {
    let text: String
    var trailing: String? = nil

    init(_ text: String, trailing: String? = nil) {
        self.text = text
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            Text(text)
            Spacer()
            if let trailing { Text(trailing) }
        }
        .zText(.label)
        .foregroundStyle(Color.zTextMuted)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    SectionLabel("01 · Hauptziel", trailing: "Muss").padding(24)
}
