import SwiftData
import SwiftUI
import ZieleCore

@main
struct ZieleApp: App {
    private let container: ModelContainer
    private let store: DayStore
    private let cycles: CycleStore
    private let reminders = ReminderScheduler()

    init() {
        #if DEBUG
        Self.assertFontsRegistered()
        // Launch argument `-debugOffsetMinutes 1440` simulates tomorrow; the simulator always uses the Mac's clock.
        let offset = UserDefaults.standard.double(forKey: "debugOffsetMinutes") * 60
        #else
        let offset: TimeInterval = 0
        #endif
        do {
            container = try ModelContainer(for: DayPlan.self, DayReflection.self,
                                           Cycle.self, Goal.self, Tactic.self, TacticLog.self, WeekPlan.self)
        } catch {
            fatalError("Could not open the data store: \(error)")
        }
        let clock = { Date.now.addingTimeInterval(offset) }
        store = DayStore(context: container.mainContext, now: clock)
        #if DEBUG
        // Test builds: „Testzyklus“ in Einstellungen shortens every cycle to 2 weeks (applies on the next launch).
        let weeks = UserDefaults.standard.bool(forKey: DebugKeys.testCycle) ? 2 : CycleCalendar.defaultWeeks
        #else
        let weeks = CycleCalendar.defaultWeeks
        #endif
        cycles = CycleStore(context: container.mainContext, now: clock, cycleWeeks: weeks)
        #if DEBUG
        // Launch argument `-renderShareCard <dir>` writes share-light.png and share-dark.png of the running week.
        if let dir = UserDefaults.standard.string(forKey: "renderShareCard") { Self.renderShareCards(cycles: cycles, to: dir) }
        #endif
    }

    #if DEBUG
    private static func renderShareCards(cycles: CycleStore, to dir: String) {
        guard let cycle = try? cycles.startedCycle(),
              let week = cycles.calendar(for: cycle).week(of: cycles.today).map({ min($0, cycles.cycleWeeks) }),
              let card = try? ShareCardBuilder.card(cycle: cycle, week: week, cycles: cycles,
                                                    handle: UserDefaults.standard.string(forKey: "shareHandle") ?? "") else { return }
        // `-renderShareCardStress YES` renders a full week instead: 9 tactics, 3 goals × 3 metrics, 6 week goals, 30-char handle.
        let rendered = UserDefaults.standard.bool(forKey: "renderShareCardStress") ? stressCard(from: card) : card
        for (name, scheme) in [("light", ColorScheme.light), ("dark", .dark)] {
            let url = URL(fileURLWithPath: dir).appending(path: "share-\(name).png")
            // Same bytes the share sheet exports.
            try? ShareCardRenderer.image(rendered, scheme: scheme).flatMap(ShareCardImage.init)?.png.write(to: url)
        }
    }

    private static func stressCard(from card: ShareCard) -> ShareCard {
        var card = card
        let metric = ShareMetric(title: "Kennzahl", current: 75, target: 76, unit: "kg", met: false)
        card.goals = (1...3).map { ShareGoal(title: "Ziel mit einem längeren Titel \($0)", metrics: [metric, metric, metric]) }
        card.weekGoals = (1...3).map { ShareWeekGoal(text: "Hauptziel \($0)", done: $0 == 1, main: true) }
            + (1...3).map { ShareWeekGoal(text: "Weiteres Ziel \($0)", done: false, main: false) }
        card.handle = "@ein_sehr_langer_handle_name_30"
        return card
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootTabView(store: store, cycles: cycles)
                .environment(\.dayStore, store)
                .environment(\.cycleStore, cycles)
                .environment(\.reminders, reminders)
                .tint(Color.zFill)
                .background(Color.zBg)
        }
        .modelContainer(container)
    }

    #if DEBUG
    private static func assertFontsRegistered() {
        let names = ["Inter-Regular", "Inter-Medium", "Inter-Bold", "Inter-ExtraBold",
                     "JetBrainsMono-Regular", "JetBrainsMono-Medium"]
        for name in names {
            assert(UIFont(name: name, size: 12) != nil, "Font not registered: \(name)")
        }
    }
    #endif
}
