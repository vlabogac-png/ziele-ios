import SwiftData
import SwiftUI
import ZieleCore

struct RootTabView: View {
    let store: DayStore
    let cycles: CycleStore

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.reminders) private var reminders
    @Query private var allCycles: [Cycle]
    @State private var needsOnboarding = false
    @State private var tab = 0
    @State private var nextCycle: NextCycle?
    @State private var finishedOnboarding = false
    @State private var showReminderSheet = false

    private struct NextCycle: Identifiable {
        let id = UUID()
        let vision: String
        let threeYear: String
        let start: DayKey
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Heute", systemImage: "sun.max", value: 0) {
                TodayTab(store: store, cycles: cycles)
            }
            Tab("Ziele", systemImage: "target", value: 1) {
                GoalsTab()
            }
            Tab("Taktiken", systemImage: "square.grid.3x3", value: 2) {
                TacticsTab()
            }
            Tab("Review", systemImage: "chart.bar", value: 3) {
                ReviewTab(onShowTactics: { tab = 2 }) { cycle in
                    nextCycle = NextCycle(vision: cycle.vision, threeYear: cycle.threeYearVision, start: cycles.nextCycleStart(after: cycle))
                }
            }
        }
        .fullScreenCover(item: $nextCycle, onDismiss: askForReminders) { next in
            OnboardingView(cycles: cycles, isFollowUp: true, vision: next.vision, threeYear: next.threeYear, start: next.start,
                           onCancel: { nextCycle = nil }) {
                finishedOnboarding = true
                nextCycle = nil
                refresh()
            }
        }
        .fullScreenCover(isPresented: $needsOnboarding, onDismiss: askForReminders) {
            // After a cycle ended (Woche 13 missed) the next one keeps its vision.
            let previous = try? cycles.currentCycle()
            OnboardingView(cycles: cycles, isFollowUp: previous != nil, vision: previous?.vision ?? "",
                           threeYear: previous?.threeYearVision ?? "") {
                finishedOnboarding = true
                refresh()
            }
        }
        .sheet(isPresented: $showReminderSheet) { ReminderSheet(store: store) }
        .onAppear(perform: refresh)
        .onChange(of: allCycles.count) { refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
    }

    /// „Damit du dranbleibst“ over Heute, once, after a completed (not cancelled) onboarding.
    private func askForReminders() {
        guard finishedOnboarding else { return }
        finishedOnboarding = false
        tab = 0
        Task {
            if await reminders?.shouldAskAfterOnboarding() == true { showReminderSheet = true }
        }
    }

    private func refresh() {
        needsOnboarding = (try? cycles.needsOnboarding()) ?? false
    }
}
