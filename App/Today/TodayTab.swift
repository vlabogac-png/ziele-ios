import SwiftData
import SwiftUI
import ZieleCore

/// Heute tab: routes the selected day to Tag planen (not started), Heute (started) or a read-only note.
struct TodayTab: View {
    let store: DayStore
    let cycles: CycleStore

    @Query(sort: \DayPlan.dateKey) private var allPlans: [DayPlan]
    @Query(sort: \DayReflection.dateKey) private var allReflections: [DayReflection]
    @Query(sort: \Cycle.number, order: .reverse) private var allCycles: [Cycle]
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.reminders) private var reminders

    @State private var today: DayKey
    @State private var selected: DayKey
    /// Fixed when Abendreflexion opens, so midnight can't swap the day underneath it.
    @State private var eveningDay: DayKey?
    @State private var editingDay: DayKey?
    @State private var showSettings = false

    init(store: DayStore, cycles: CycleStore) {
        self.store = store
        self.cycles = cycles
        _today = State(initialValue: store.today)
        _selected = State(initialValue: store.today)
    }

    private var week: WeekWindow { WeekWindow.containing(today, anchor: nil, calendar: store.calendar) }

    private var weekPlans: [DayKey: DayPlan] {
        var result: [DayKey: DayPlan] = [:]
        for plan in allPlans {
            if let day = plan.day, week.contains(day) { result[day] = plan }
        }
        return result
    }

    /// The cycle whose tactics are due today (a follow-up in its Startphase, spec §10.4).
    /// Reads `allCycles` so the view refreshes when cycles change.
    private var activeCycle: Cycle? {
        allCycles.isEmpty ? nil : (try? cycles.activeCycle())
    }

    /// "Startphase · noch 3 Tage bis Woche 1", "Tag 10 / 84" or "Woche 13" for a day of the active cycle.
    private func cycleDayLabel(_ day: DayKey) -> String? {
        guard let cycle = activeCycle else { return nil }
        switch cycles.phase(of: cycle, on: day) {
        case .startphase(let n): return "Startphase · noch \(n) \(n == 1 ? "Tag" : "Tage") bis Woche 1"
        case .week:
            let cal = cycles.calendar(for: cycle)
            return "Tag \(cal.dayIndex(day)) / \(cal.days)"
        case .week13: return "Woche 13"
        case .ended, nil: return nil
        }
    }

    private var selectedReflection: DayReflection? {
        allReflections.first { $0.dateKey == selected.rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .screenPadding()
            }
            .scrollDismissesKeyboard(.interactively)
            .statusBarBackground()
            .background(Color.zBg)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $eveningDay) { day in
                if let plan = allPlans.first(where: { $0.dateKey == day.rawValue }) {
                    EveningView(store: store, day: day, plan: plan,
                                reflection: allReflections.first { $0.dateKey == day.rawValue },
                                weekLabel: WeekWindow.containing(day, anchor: nil, calendar: store.calendar).label) {
                        eveningDay = nil
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(store: store)
            }
        }
        .onChange(of: selected) { editingDay = nil }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { refreshToday() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refreshToday()
        }
    }

    @ViewBuilder private var content: some View {
        let plan = weekPlans[selected]
        let strip = WeekStrip(days: week.days, today: today, selected: $selected, plans: weekPlans,
                              isEditable: store.isEditable)
        if editingDay == selected, plan?.startedAt != nil, store.isEditable(selected) {
            PlanDayView(store: store, day: selected, overview: WeekOverview(week: week, plans: weekPlans),
                        weekLabel: week.label, dayLabel: cycleDayLabel(selected), cycle: activeCycle, strip: strip, isEditing: true, onSettings: { showSettings = true },
                        onDone: { editingDay = nil })
                .id("edit-\(selected.rawValue)")
        } else if plan?.startedAt != nil, let plan {
            TodayView(store: store, day: selected, today: today, plan: plan, reflection: selectedReflection,
                      weekLabel: week.label, dayLabel: cycleDayLabel(selected), cycle: activeCycle,
                      readOnly: !store.isEditable(selected), strip: strip,
                      onReflect: { eveningDay = selected }, onEdit: { editingDay = selected },
                      onSettings: { showSettings = true })
        } else if store.isEditable(selected) {
            PlanDayView(store: store, day: selected, overview: WeekOverview(week: week, plans: weekPlans),
                        weekLabel: week.label, dayLabel: cycleDayLabel(selected), cycle: activeCycle, strip: strip,
                        onSettings: { showSettings = true })
                .id(selected)
        } else {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(trail: "Woche \(week.label)", current: selected.weekdayLong,
                             title: selected.shortWithWeekday, onSettings: { showSettings = true })
                strip
                Text("Nicht geplant.").zText(.body).foregroundStyle(Color.zTextMuted)
            }
        }
    }

    /// Moves "heute" forward after midnight (foreground or significant time change).
    private func refreshToday() {
        let now = store.today
        // While Abendreflexion or plan editing is open, keep the selected day; it moves on next refresh.
        if now != today, eveningDay == nil, editingDay == nil {
            if selected == today || !store.isEditable(selected) { selected = now }
            today = now
        }
        Task { await reminders?.sync(store: store) }
    }
}
