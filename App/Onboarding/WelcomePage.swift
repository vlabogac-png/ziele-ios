import SwiftUI
import ZieleCore

/// „12 Wochen sind dein Jahr.“ – the whole 12WY explanation in one screen (spec §5.0).
struct WelcomePage: View {
    let cycles: CycleStore
    let onSeeded: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Ziele · 12-Week-Year").zText(.label).foregroundStyle(Color.zTextMuted).padding(.top, 28)
                Text("12 Wochen sind dein Jahr.")
                    .zText(.display).foregroundStyle(Color.zText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .accessibilityAddTraits(.isHeader)
                Text("Ein Jahr ist zu lang, um den Überblick zu behalten. Deshalb scheitern die meisten Jahresvorsätze. 12 Wochen nicht: Du setzt dir wenige Ziele und tust jede Woche das, was dich weiterbringt.")
                    .zText(.bodyLarge).foregroundStyle(Color.zTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                VStack(spacing: 0) {
                    row("Ziel", title: "Sportlicher Körper", caption: "Was du in 12 Wochen schaffen willst")
                    row("Taktik", title: "3× pro Woche Krafttraining", caption: "Was du dafür tust – das hast du in der Hand")
                    HStack(alignment: .center, spacing: 14) {
                        Text("Heute").zText(.label).foregroundStyle(Color.zTextMuted).frame(width: 66, alignment: .leading)
                        Checkbox(checked: true)
                        Text("Krafttraining").zText(.goal).foregroundStyle(Color.zText)
                        Spacer()
                    }
                    .padding(.vertical, 14)
                }
                .padding(.top, 22)
                .accessibilityElement(children: .combine)

                Text("≈ 3 Minuten · danach legst du sofort los").zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 18)

                #if DEBUG
                Button("Zyklus 1 mit Beispieldaten laden") {
                    if (try? DeveloperSeed.applyZyklus1(cycles: cycles)) != nil { onSeeded() }
                }
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(minHeight: Metrics.touchMin)
                .padding(.top, 24)
                #endif
            }
            .padding(.horizontal, Metrics.screenX)
        }
    }

    private func row(_ label: String, title: String, caption: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(label).zText(.label).foregroundStyle(Color.zTextMuted).frame(width: 66, alignment: .leading).padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).zText(.goal).foregroundStyle(Color.zText)
                Text(caption).zText(.breadcrumb).foregroundStyle(Color.zTextSecondary)
            }
            Spacer()
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorder).frame(height: 1) }
    }
}
