import SwiftUI
import ZieleCore

/// Tag planen: Hauptziel, up to 2 Ziele, up to 4 To-dos, with the week in view.
struct PlanDayView<Strip: View>: View {
    let store: DayStore
    let day: DayKey
    let overview: WeekOverview
    let weekLabel: String
    /// "Tag 10 / 84" while a cycle runs (84 = cycle days)
    var dayLabel: String? = nil
    /// Current cycle, for the week's tactics and "→ Taktik" chips.
    var cycle: Cycle? = nil
    let strip: Strip
    /// Editing an already started day: "Speichern" instead of "Tag starten".
    var isEditing = false
    let onSettings: () -> Void
    var onDone: () -> Void = {}

    @Environment(\.reminders) private var reminders
    @Environment(\.cycleStore) private var cycles
    @State private var pickerFor: Field?
    @State private var main = PlanItem(text: "")
    // One PlanItem per row: Array(repeating:) would give every row the same id.
    @State private var secondary: [PlanItem] = (0..<PlanLimits.secondary).map { _ in PlanItem(text: "") }
    @State private var todos: [PlanItem] = (0..<PlanLimits.todos).map { _ in PlanItem(text: "") }
    @State private var loaded = false
    @State private var note: String?
    @State private var error: String?
    @FocusState private var focus: Field?

    private enum Field: Hashable, Identifiable {
        case main, secondary(Int), todo(Int)
        var id: Self { self }
    }

    private var canStart: Bool { !main.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(trail: "Woche \(weekLabel)", current: isEditing ? "Plan bearbeiten" : "Tag planen",
                         title: day.weekdayLong,
                         onSettings: onSettings)
            Text([day.full, dayLabel].compactMap { $0 }.joined(separator: " · "))
                .zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 6)

            weekCard.padding(.top, 22)

            if let cycle, let plan = weekGoals(cycle) {
                WeekGoalsCard(cycle: cycle, plan: plan).padding(.top, 12)
            }

            if let note {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("Notiz von gestern")
                    Text(note).zText(.body).foregroundStyle(Color.zTextSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .surfaceCard()
                .padding(.top, 12)
            }

            SectionLabel("01 · Hauptziel", trailing: "Muss").padding(.top, 28)
            mainField
                .padding(.top, 8)

            SectionLabel("02–03 · Ziele", trailing: "Sollte").padding(.top, 26)
            secondaryFields

            SectionLabel("Kleine To-dos", trailing: "3–4").padding(.top, 26)
            VStack(spacing: 0) {
                ForEach(todos.indices, id: \.self) { i in
                    PlanField(prefix: "–", placeholder: "To-do hinzufügen", text: $todos[i].text,
                              accessibilityLabel: "To-do \(i + 1)")
                        .focused($focus, equals: .todo(i))
                        .submitLabel(i == todos.count - 1 ? .done : .next)
                        .onSubmit { focus = next(after: .todo(i)) }
                }
            }
            .padding(.top, 4)

            PrimaryButton(isEditing ? "Speichern" : "Tag starten", enabled: canStart, action: start)
                .padding(.top, 32)
            if isEditing {
                Button("Abbrechen", action: onDone)
                    .font(.custom("Inter-Medium", size: 14, relativeTo: .body))
                    .foregroundStyle(Color.zTextSecondary)
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                    .padding(.top, 10)
            }
        }
        .onAppear(perform: load)
        .sheet(item: $pickerFor) { field in
            if let cycle {
                TacticPicker(day: day, cycle: cycle) { tactic in pick(tactic, for: field) }
                    .presentationDetents([.medium])
            }
        }
        .alert("Tag konnte nicht gestartet werden", isPresented: .constant(error != nil)) {
            Button("OK") { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private var mainField: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("", text: $main.text, prompt: Text("Was muss heute passieren?").foregroundStyle(Color.zPlaceholder),
                      axis: .vertical)
                .zText(.goal)
                .foregroundStyle(Color.zText)
                .focused($focus, equals: .main)
                .submitLabel(.next)
                .onChange(of: main.text) { _, text in advanceOnNewline(text, from: .main) }
                .accessibilityLabel("Hauptziel")
                .frame(minHeight: Metrics.touchMin - 14)
            if cycle != nil {
                TacticChip(title: tacticTitle(main.tacticID)) { pickerFor = .main }
                    .padding(.top, -6)
            }
        }
        .outlinedCard()
    }

    private var secondaryFields: some View {
        VStack(spacing: 0) {
            ForEach(secondary.indices, id: \.self) { i in
                PlanField(prefix: String(format: "%02d", i + 2), placeholder: "Ziel", text: $secondary[i].text,
                          accessibilityLabel: "Ziel \(i + 2)",
                          trailing: cycle == nil ? nil : AnyView(
                            TacticChip(title: tacticTitle(secondary[i].tacticID)) { pickerFor = .secondary(i) }))
                    .focused($focus, equals: .secondary(i))
                    .submitLabel(.next)
                    .onSubmit { focus = next(after: .secondary(i)) }
            }
        }
        .padding(.top, 4)
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Blick auf die Woche", trailing: weekLabel)
            strip
            HStack {
                stat("Tage geplant", "\(overview.plannedDays) / 7")
                Spacer()
                stat("Hauptziele", "\(overview.mainsDone) / \(overview.plannedDays)")
            }
            if let cycle, let cycles, let week = cycles.calendar(for: cycle).week(of: day), week <= cycles.cycleWeeks {
                weekTactics(cycle: cycle, week: week, cycles: cycles)
            }
        }
        .surfaceCard()
    }

    /// Tactics of the week with "done / Soll" and the running week score.
    @ViewBuilder
    private func weekTactics(cycle: Cycle, week: Int, cycles: CycleStore) -> some View {
        let window = cycles.calendar(for: cycle).window(week: week)
        let tactics = ((try? cycles.allTactics(of: cycle)) ?? []).filter { t in window.days.contains { cycles.isActive(t, on: $0) } }
        let score = (try? cycles.weekScores(cycle: cycle, week: week))?.total.percent
        if !tactics.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(tactics, id: \.uid) { t in
                    let progress = weekProgress(t, window: window, cycles: cycles)
                    HStack {
                        Text(t.title).zText(.body).foregroundStyle(Color.zText)
                        Spacer()
                        Text("\(progress.done) / \(progress.soll)").zText(.number).foregroundStyle(Color.zText)
                    }
                    .accessibilityElement(children: .combine)
                }
                HStack {
                    Text("Score diese Woche").zText(.body).foregroundStyle(Color.zTextSecondary)
                    Spacer()
                    Text(score.map { "\($0) %" } ?? "—").zText(.number).foregroundStyle(Color.zText)
                }
                .accessibilityElement(children: .combine)
            }
            .padding(.top, 4)
            .overlay(alignment: .top) { Divider().overlay(Color.zBorder).offset(y: -4) }
        }
    }

    /// Done days this week vs. this week's Soll (daily: active days, x/Woche: x, einmalig: 1).
    private func weekProgress(_ t: Tactic, window: WeekWindow, cycles: CycleStore) -> (done: Int, soll: Int) {
        let active = window.days.filter { cycles.isActive(t, on: $0) }
        let done = active.filter { (try? cycles.isDone(t, on: $0)) ?? false }.count
        switch cycles.period(of: t, on: active.last ?? day)?.schedule.kind ?? .daily {
        case .daily: return (done, active.count)
        case .perWeek: return (min(done, cycles.period(of: t, on: active.last ?? day)?.schedule.timesPerWeek ?? 1),
                               cycles.period(of: t, on: active.last ?? day)?.schedule.timesPerWeek ?? 1)
        case .once: return (min(done, 1), 1)
        }
    }

    /// The started week plan of the week this day belongs to.
    private func weekGoals(_ cycle: Cycle) -> WeekPlan? {
        guard let cycles, let week = cycles.calendar(for: cycle).week(of: day), week <= cycles.cycleWeeks,
              let plan = try? cycles.weekPlan(cycle, week: week), plan.startedAt != nil else { return nil }
        return plan
    }

    private func tacticTitle(_ uid: UUID?) -> String? {
        guard let uid else { return nil }
        return (try? cycles?.tactic(uid: uid))??.title
    }

    private func pick(_ tactic: Tactic, for field: Field) {
        switch field {
        case .main:
            main.text = tactic.title
            main.tacticID = tactic.uid
        case .secondary(let i):
            secondary[i].text = tactic.title
            secondary[i].tacticID = tactic.uid
        case .todo:
            break
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label).zText(.body).foregroundStyle(Color.zTextSecondary)
            Text(value).zText(.number).foregroundStyle(Color.zText)
        }
        .accessibilityElement(children: .combine)
    }

    /// The Hauptziel field wraps lines, so Return arrives as a newline: treat it as "next field".
    private func advanceOnNewline(_ text: String, from field: Field) {
        guard text.contains("\n") else { return }
        main.text = text.replacingOccurrences(of: "\n", with: "")
        focus = next(after: field)
    }

    private func next(after field: Field) -> Field? {
        switch field {
        case .main: .secondary(0)
        case .secondary(let i): i + 1 < secondary.count ? .secondary(i + 1) : .todo(0)
        case .todo(let i): i + 1 < todos.count ? .todo(i + 1) : nil
        }
    }

    private func load() {
        guard !loaded, let draft = try? store.draft(for: day) else { return }
        loaded = true
        if let existing = draft.main { main = existing }
        for (i, item) in draft.secondary.prefix(PlanLimits.secondary).enumerated() { secondary[i] = item }
        for (i, item) in draft.todos.prefix(PlanLimits.todos).enumerated() { todos[i] = item }
        note = try? store.noteFromYesterday(for: day)
    }

    private func start() {
        do {
            try store.startDay(day, main: main, secondary: secondary, todos: todos)
        } catch {
            self.error = (error as? PlanError)?.message ?? error.localizedDescription
            return
        }
        focus = nil
        onDone()
        Task { await reminders?.sync(store: store) }
    }
}
