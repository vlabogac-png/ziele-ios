import SwiftData
import SwiftUI
import UserNotifications
import ZieleCore

/// Reminder times and data export.
struct SettingsView: View {
    let store: DayStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.reminders) private var reminders
    @AppStorage(ReminderKeys.morningEnabled) private var morningEnabled = true
    @AppStorage(ReminderKeys.morningMinutes) private var morningMinutes = 7 * 60 + 30
    @AppStorage(ReminderKeys.eveningEnabled) private var eveningEnabled = true
    @AppStorage(ReminderKeys.eveningMinutes) private var eveningMinutes = 21 * 60
    @AppStorage(ReminderKeys.weeklyEnabled) private var weeklyEnabled = true
    @AppStorage(ReminderKeys.weeklyWeekday) private var weeklyWeekday = 1
    @AppStorage(ReminderKeys.weeklyMinutes) private var weeklyMinutes = 18 * 60
    @AppStorage("shareHandle") private var shareHandle = ""
    @AppStorage(CheckFeedback.soundKey) private var checkSound = true
    @AppStorage(DebugKeys.testCycle) private var testCycle = false
    @State private var denied = false
    @State private var exportURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Einstellungen").zText(.h1).foregroundStyle(Color.zText)

                    SectionLabel("Erinnerungen").padding(.top, 28)
                    reminderRow("Tag planen", enabled: $morningEnabled, minutes: $morningMinutes)
                    reminderRow("Abendreflexion", enabled: $eveningEnabled, minutes: $eveningMinutes)
                    reminderRow("Wochenplanung", enabled: $weeklyEnabled, minutes: $weeklyMinutes)
                    Picker("Wochentag", selection: $weeklyWeekday) {
                        ForEach(Array(zip(1...7, ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"])), id: \.0) {
                            Text($0.1).tag($0.0)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.zText)
                    .disabled(!weeklyEnabled)
                    .frame(minHeight: Metrics.touchMin)
                    if denied {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Mitteilungen sind in den iOS-Einstellungen ausgeschaltet.")
                                .zText(.body)
                                .foregroundStyle(Color.zTextMuted)
                            Button("iOS-Einstellungen öffnen") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .zText(.body)
                            .foregroundStyle(Color.zText)
                            .frame(minHeight: Metrics.touchMin)
                        }
                        .padding(.top, 12)
                    }

                    SectionLabel("Abhaken").padding(.top, 28)
                    HStack(spacing: 12) {
                        Text("Ton beim Abhaken").zText(.body).foregroundStyle(Color.zText)
                        Spacer()
                        Toggle(isOn: $checkSound) { Text("Ton beim Abhaken") }
                            .labelsHidden()
                            .toggleStyle(ZToggleStyle())
                            .fixedSize()
                    }
                    .frame(minHeight: Metrics.touchMin)
                    .padding(.vertical, 6)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }

                    SectionLabel("Share-Karte").padding(.top, 28)
                    TextField("Handle für die Share-Karte", text: $shareHandle,
                              prompt: Text("@deinname").foregroundStyle(Color.zPlaceholder))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .zText(.body).foregroundStyle(Color.zText)
                        .frame(minHeight: Metrics.touchMin)
                        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                        .accessibilityLabel("Handle für die Share-Karte")

                    SectionLabel("Daten").padding(.top, 28)
                    if let exportURL {
                        ShareLink(item: exportURL) {
                            Text("Daten exportieren")
                                .zText(.body)
                                .foregroundStyle(Color.zText)
                                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)
                        }
                        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                    }

                    #if DEBUG
                    SectionLabel("Test").padding(.top, 28)
                    HStack(spacing: 12) {
                        Text("Testzyklus: 2 Wochen").zText(.body).foregroundStyle(Color.zText)
                        Spacer()
                        Toggle(isOn: $testCycle) { Text("Testzyklus: 2 Wochen") }
                            .labelsHidden()
                            .toggleStyle(ZToggleStyle())
                            .fixedSize()
                    }
                    .frame(minHeight: Metrics.touchMin)
                    .padding(.vertical, 6)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                    Text("Jeder Zyklus dauert 2 statt 12 Wochen, danach folgt Woche 13. Wirkt nach dem Neustart der App. Nur im Test-Build.")
                        .zText(.body)
                        .foregroundStyle(Color.zTextMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                    #endif

                    Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")")
                        .zText(.number)
                        .foregroundStyle(Color.zTextMuted)
                        .padding(.top, 28)
                }
                .padding(.horizontal, Metrics.screenX)
                .padding(.top, 24)
            }
            .background(Color.zBg)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }.foregroundStyle(Color.zText)
                }
            }
        }
        .task {
            denied = await reminders?.authorizationStatus() == .denied
            exportURL = writeExport()
        }
        .onChange(of: [morningEnabled, eveningEnabled, weeklyEnabled]) { resync() }
        .onChange(of: [morningMinutes, eveningMinutes, weeklyMinutes, weeklyWeekday]) { resync() }
    }

    private func reminderRow(_ title: String, enabled: Binding<Bool>, minutes: Binding<Int>) -> some View {
        HStack(spacing: 12) {
            Text(title).zText(.body).foregroundStyle(Color.zText)
            Spacer()
            DatePicker(title, selection: timeBinding(minutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .disabled(!enabled.wrappedValue)
                .opacity(enabled.wrappedValue ? 1 : 0.4)
                .accessibilityLabel("\(title), Uhrzeit")
            Toggle(isOn: enabled) { Text(title) }
                .labelsHidden()
                .toggleStyle(ZToggleStyle())
                .fixedSize()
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

    private func resync() {
        Task {
            await reminders?.requestAuthorizationIfNeeded()
            await reminders?.sync(store: store)
            denied = await reminders?.authorizationStatus() == .denied
        }
    }

    private func writeExport() -> URL? {
        let ctx = store.context
        guard let data = try? DataExport.json(
            plans: store.allPlans(), reflections: store.allReflections(),
            cycles: ctx.fetch(FetchDescriptor<Cycle>()), goals: ctx.fetch(FetchDescriptor<Goal>()),
            tactics: ctx.fetch(FetchDescriptor<Tactic>()), logs: ctx.fetch(FetchDescriptor<TacticLog>()),
            weekPlans: ctx.fetch(FetchDescriptor<WeekPlan>()), exportedAt: store.currentDate) else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "ziele-export-\(store.today.rawValue).json")
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }
}
