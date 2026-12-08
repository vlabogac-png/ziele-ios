import SwiftUI
import ZieleCore

/// „Damit du dranbleibst.“ – shown once over Heute after onboarding (spec 2026-10-16 §5).
struct ReminderSheet: View {
    let store: DayStore
    @Environment(\.reminders) private var reminders
    @Environment(\.dismiss) private var dismiss
    @State private var times = ReminderSettings()
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Letzter Schritt").zText(.label).foregroundStyle(Color.zTextMuted).padding(.top, 28)
            Text("Damit du dranbleibst.")
                .zText(.h1).foregroundStyle(Color.zText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            Text("Die meisten scheitern nicht am Ziel, sondern am Vergessen. Morgens erinnern wir dich ans Planen, abends an die Reflexion und sonntags an die Wochenplanung.")
                .zText(.bodyLarge).foregroundStyle(Color.zTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)

            VStack(spacing: 0) {
                row("Tag planen", minutes: $times.morningMinutes)
                row("Abendreflexion", minutes: $times.eveningMinutes)
                row("Wochenplanung · Sonntag", minutes: $times.weeklyMinutes)
            }
            .padding(.top, 18)

            Spacer(minLength: 20)
            PrimaryButton("Erinnerungen einschalten", enabled: !busy) { answer(enable: true) }
            Button("Später") { answer(enable: false) }
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                .disabled(busy)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, Metrics.screenX)
        .background(Color.zBg)
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled()
    }

    private func row(_ title: String, minutes: Binding<Int>) -> some View {
        HStack(spacing: 12) {
            Text(title).zText(.body).foregroundStyle(Color.zText)
            Spacer()
            DatePicker(title, selection: timeBinding(minutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .accessibilityLabel("\(title), Uhrzeit")
        }
        .frame(minHeight: Metrics.touchMin)
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
    }

    /// Minutes after midnight ↔ a Date today, for DatePicker.
    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        let calendar = store.calendar
        return Binding(
            get: {
                calendar.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60,
                              second: 0, of: .now) ?? .now
            },
            set: { date in
                let c = calendar.dateComponents([.hour, .minute], from: date)
                minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
    }

    /// Times first, then the iOS prompt, then scheduling; a denied prompt just closes the sheet.
    private func answer(enable: Bool) {
        busy = true
        Task {
            await reminders?.answerSheet(enable: enable, times: times, store: store)
            dismiss()
        }
    }
}
