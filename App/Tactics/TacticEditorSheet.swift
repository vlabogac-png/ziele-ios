import SwiftUI
import ZieleCore

/// Add or edit a tactic. Rhythm/target changes apply from today; pause, resume, end, delete.
struct TacticEditorSheet: View {
    let cycle: Cycle
    let goal: Goal?
    let tactic: Tactic?

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dismiss) private var dismiss
    @State private var goalUID: UUID?
    @State private var title = ""
    @State private var rhythm: ScheduleKind = .daily
    @State private var timesPerWeek = 3
    @State private var dueWeek = 1
    @State private var kind: TacticKind = .check
    @State private var unit = ""
    @State private var targetText = ""
    @State private var valueMode: ValueMode = .replace
    @State private var confirmTooMany = false
    @State private var confirmEnd = false
    @State private var error: String?
    @State private var loaded = false

    private var isNew: Bool { tactic == nil }
    /// Paused tactics keep their last rhythm; resume first, then change it.
    private var scheduleEditable: Bool {
        guard let tactic, let cycles else { return true }
        return cycles.isActive(tactic, on: cycles.today) || cycles.isPlanned(tactic)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isNew ? "Neue Taktik" : "Taktik").zText(.h1).foregroundStyle(Color.zText)

                    SectionLabel("Ziel").padding(.top, 24)
                    Picker("Ziel", selection: $goalUID) {
                        ForEach(goals, id: \.uid) { g in Text(g.title).tag(Optional(g.uid)) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.zText)
                    .disabled(!isNew)
                    .frame(minHeight: Metrics.touchMin)

                    SectionLabel("Titel").padding(.top, 16)
                    TextField("", text: $title, prompt: Text("z. B. Lesen").foregroundStyle(Color.zPlaceholder))
                        .zText(.goal).foregroundStyle(Color.zText)
                        .frame(minHeight: Metrics.touchMin)
                        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }

                    SectionLabel("Rhythmus").padding(.top, 20)
                    Picker("Rhythmus", selection: $rhythm) {
                        Text("täglich").tag(ScheduleKind.daily)
                        Text("pro Woche").tag(ScheduleKind.perWeek)
                        Text("einmalig").tag(ScheduleKind.once)
                    }
                    .pickerStyle(.segmented)
                    .disabled(!scheduleEditable)
                    .padding(.top, 8)
                    if rhythm == .perWeek {
                        Stepper("\(timesPerWeek)× pro Woche", value: $timesPerWeek, in: 1...6)
                            .zText(.body).disabled(!scheduleEditable).frame(minHeight: Metrics.touchMin)
                    } else if rhythm == .once {
                        Stepper("in Woche \(dueWeek)", value: $dueWeek, in: 1...(cycles?.cycleWeeks ?? CycleCalendar.defaultWeeks))
                            .zText(.body).disabled(!scheduleEditable).frame(minHeight: Metrics.touchMin)
                    }
                    if !scheduleEditable {
                        Text("Pausiert – erst fortsetzen, dann Rhythmus ändern.").zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
                    }

                    SectionLabel("Art").padding(.top, 20)
                    Picker("Art", selection: $kind) {
                        Text("Haken").tag(TacticKind.check)
                        Text("Wert").tag(TacticKind.value)
                    }
                    .pickerStyle(.segmented)
                    .disabled(!isNew)
                    .padding(.top, 8)

                    if kind == .value {
                        HStack(spacing: 12) {
                            field("Einheit", text: $unit, prompt: "g, kg, cm")
                            field("Zielwert (optional)", text: $targetText, prompt: "140", numeric: true)
                                .disabled(!scheduleEditable)
                        }
                        .padding(.top, 16)
                        SectionLabel("Eingabe").padding(.top, 16)
                        Picker("Eingabe", selection: $valueMode) {
                            Text("addieren").tag(ValueMode.sum)
                            Text("ersetzen").tag(ValueMode.replace)
                        }
                        .pickerStyle(.segmented)
                        .padding(.top, 8)
                        Text(valueMode == .sum ? "Mehrere Einträge am Tag werden addiert (Protein)." : "Der letzte Eintrag zählt (Gewicht).")
                            .zText(.breadcrumb).foregroundStyle(Color.zTextMuted).padding(.top, 6)
                    }

                    PrimaryButton(isNew ? "Anlegen" : "Speichern",
                                  enabled: !title.trimmingCharacters(in: .whitespaces).isEmpty && goalUID != nil,
                                  action: saveTapped)
                        .padding(.top, 28)

                    if let tactic, let cycles { lifecycleActions(tactic, cycles: cycles) }
                }
                .padding(.horizontal, Metrics.screenX)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
            .background(Color.zBg)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }.foregroundStyle(Color.zText)
                }
            }
        }
        .onAppear(perform: load)
        .confirmationDialog("Sicher? Weniger ist mehr.", isPresented: $confirmTooMany, titleVisibility: .visible) {
            Button("Trotzdem anlegen") { save() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Mehr als 3 Taktiken in einem Ziel oder mehr als 8 insgesamt machen es schwer, dranzubleiben.")
        }
        .confirmationDialog("Taktik beenden?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Beenden", role: .destructive) { act { try $0.end(tactic!) } }
        } message: {
            Text("Bisherige Einträge bleiben in der Statistik.")
        }
        .alert("Nicht möglich", isPresented: .constant(error != nil)) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }

    @ViewBuilder
    private func lifecycleActions(_ tactic: Tactic, cycles: CycleStore) -> some View {
        let active = cycles.isActive(tactic, on: cycles.today) || cycles.isPlanned(tactic)
        let canDelete = ((try? cycles.logs(of: tactic)) ?? []).isEmpty
        VStack(spacing: 0) {
            if tactic.endedKey == nil {
                actionRow(active ? "Pausieren" : "Fortsetzen") { act { try active ? $0.pause(tactic) : $0.resume(tactic) } }
                actionRow("Beenden") { confirmEnd = true }
            }
            if canDelete {
                actionRow("Löschen") { act { try $0.delete(tactic) } }
            }
        }
        .padding(.top, 16)
    }

    private func actionRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).zText(.body).foregroundStyle(Color.zTextSecondary)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func field(_ label: String, text: Binding<String>, prompt: String, numeric: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel(label)
            TextField("", text: text, prompt: Text(prompt).foregroundStyle(Color.zPlaceholder))
                .keyboardType(numeric ? .decimalPad : .default)
                .zText(.body).foregroundStyle(Color.zText)
                .frame(minHeight: Metrics.touchMin)
                .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
        }
    }

    private var goals: [Goal] { (try? cycles?.goals(of: cycle)) ?? [] }

    private var schedule: Schedule {
        switch rhythm {
        case .daily: .daily
        case .perWeek: .perWeek(timesPerWeek)
        case .once: .once(week: dueWeek)
        }
    }

    private var target: Double? { kind == .value ? NumberText.parse(targetText) : nil }

    private func load() {
        guard !loaded else { return }
        loaded = true
        goalUID = goal?.uid ?? goals.first?.uid
        guard let tactic, let cycles else { return }
        title = tactic.title
        kind = tactic.kind
        unit = tactic.unit
        valueMode = tactic.valueMode
        if let p = cycles.period(of: tactic, on: cycles.today) ?? tactic.periods.last(where: { $0.toKey == nil }) ?? tactic.periods.last {
            rhythm = p.schedule.kind
            timesPerWeek = p.schedule.timesPerWeek
            dueWeek = p.schedule.dueWeek
            targetText = p.target.map(NumberText.string) ?? ""
        }
    }

    private func saveTapped() {
        guard isNew, let cycles, let g = goals.first(where: { $0.uid == goalUID }) else { return save() }
        if (try? cycles.softLimitWarning(adding: g)) == true { confirmTooMany = true } else { save() }
    }

    private func save() {
        guard let cycles else { return }
        do {
            if let tactic {
                tactic.unit = unit
                let current = cycles.period(of: tactic, on: cycles.today)
                let scheduleChanged = scheduleEditable && current?.schedule != schedule
                let targetChanged = scheduleEditable && current?.target != target
                try cycles.updateTactic(tactic, title: title,
                                        schedule: scheduleChanged ? schedule : nil,
                                        target: targetChanged ? .some(target) : nil,
                                        valueMode: kind == .value ? valueMode : nil)
            } else if let g = goals.first(where: { $0.uid == goalUID }) {
                _ = try cycles.addTactic(TacticDraft(title: title, kind: kind, unit: kind == .value ? unit : "",
                                                     valueMode: valueMode, schedule: schedule, target: target), to: g)
            }
            dismiss()
        } catch {
            self.error = (error as? CycleError)?.message ?? error.localizedDescription
        }
    }

    private func act(_ body: (CycleStore) throws -> Void) {
        guard let cycles else { return }
        do {
            try body(cycles)
            dismiss()
        } catch {
            self.error = (error as? CycleError)?.message ?? error.localizedDescription
        }
    }
}

extension CycleError {
    /// German copy for alerts.
    var message: String {
        switch self {
        case .tooManyGoals: "Höchstens drei Ziele pro Zyklus."
        case .tooManyMetrics: "Höchstens drei Kennzahlen pro Ziel."
        case .tooManyTactics: "Zum Start höchstens fünf Taktiken pro Ziel."
        case .emptyTitle: "Bitte einen Titel eingeben."
        case .invalidMetric: "Start- und Zielwert dürfen nicht gleich sein."
        case .notMonday: "Ein Zyklus beginnt immer an einem Montag."
        case .hasEntries: "Es gibt schon Einträge. Beenden statt löschen."
        case .notEditable: "Das geht für diesen Tag oder diese Taktik nicht mehr."
        case .noCycle: "Es gibt noch keinen Zyklus."
        case .alreadySeeded: "Es gibt bereits einen Zyklus."
        case .startOutOfRange: "Dieser Start liegt zu weit zurück oder zu weit in der Zukunft."
        }
    }
}
