import SwiftUI
import ZieleCore

/// „Karte teilen“: preview of the rendered card, Hell/Dunkel, iOS share sheet.
struct ShareCardSheet: View {
    let cycle: Cycle
    let week: Int

    @Environment(\.cycleStore) private var cycles
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dismiss) private var dismiss
    @AppStorage("shareHandle") private var handle = ""
    @State private var dark: Bool?
    @State private var image: UIImage?

    var body: some View {
        let isDark = dark ?? (systemScheme == .dark)
        VStack(spacing: 0) {
            Text("Karte teilen").zText(.goal).foregroundStyle(Color.zText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 24)
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
                        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Color.zBorder, lineWidth: 1))
                        .accessibilityLabel("Vorschau der Share-Karte, Woche \(week)")
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 16)

            Picker("Darstellung", selection: Binding(get: { isDark }, set: { dark = $0 })) {
                Text("Hell").tag(false)
                Text("Dunkel").tag(true)
            }
            .pickerStyle(.segmented)

            if let image, let file = ShareCardImage(image) {
                ShareLink(item: file, preview: SharePreview("Woche \(week)", image: Image(uiImage: image))) {
                    Text("Teilen")
                        .font(.custom("Inter-Bold", size: 16, relativeTo: .body))
                        .frame(maxWidth: .infinity, minHeight: Metrics.button)
                        .foregroundStyle(Color.zOnFill)
                        .background(Color.zFill, in: RoundedRectangle(cornerRadius: Metrics.radiusButton))
                }
                .padding(.top, 16)
            }
            Button("Schließen") { dismiss() }
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                .padding(.top, 4)
        }
        .padding(.horizontal, Metrics.screenX)
        .padding(.bottom, 8)
        .background(Color.zBg)
        .task(id: isDark) { render(dark: isDark) }
    }

    private func render(dark: Bool) {
        guard let cycles, let card = try? ShareCardBuilder.card(cycle: cycle, week: week, cycles: cycles, handle: handle) else { return }
        image = ShareCardRenderer.image(card, scheme: dark ? .dark : .light)
    }
}
