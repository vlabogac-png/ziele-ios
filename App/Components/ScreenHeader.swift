import SwiftUI

/// Breadcrumb ("Woche 12.–18.10. / **Heute**"), optional mono meta on the right, H1 title.
struct ScreenHeader: View {
    let trail: String
    let current: String
    let title: String
    var meta: String? = nil
    var onSettings: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                (Text(trail + " / ").foregroundStyle(Color.zTextMuted)
                    + Text(current).foregroundStyle(Color.zText).font(.custom("Inter-Medium", size: 13, relativeTo: .subheadline)))
                    .zText(.breadcrumb)
                Spacer()
                if let meta {
                    Text(meta).zText(.number).foregroundStyle(Color.zTextMuted)
                }
                if let onSettings {
                    Button(action: onSettings) {
                        Image(systemName: "gearshape")
                            .foregroundStyle(Color.zTextMuted)
                            .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, -14)
                    .padding(.trailing, -12)
                    .accessibilityLabel("Einstellungen")
                }
            }
            Text(title)
                .zText(.h1)
                .foregroundStyle(Color.zText)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

#Preview {
    ScreenHeader(trail: "Woche 12.–18.10.", current: "Heute", title: "Mi, 14.10.")
        .padding(24)
}
