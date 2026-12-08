import SwiftData
import SwiftUI
import ZieleCore

enum ReviewRoute: Hashable {
    case review(Int)
    case plan(Int)
}

/// Review tab: what is due (Woche abschließen / planen), the running week, past weeks; Woche 13.
struct ReviewTab: View {
    let onShowTactics: () -> Void
    var onPlanNextCycle: (Cycle) -> Void = { _ in }

    @Environment(\.cycleStore) private var cycles
    @Query(sort: \Cycle.number, order: .reverse) private var allCycles: [Cycle]
    @Query private var weekPlans: [WeekPlan]
    @Query private var logs: [TacticLog]
    @State private var path: [ReviewRoute] = []
    @State private var sharing: ShareTarget?

    private struct ShareTarget: Identifiable { let id = UUID(); let cycle: Cycle; let week: Int }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let cycle = reviewCycle, let cycles {
                    content(cycle: cycle, cycles: cycles)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .id("\(weekPlans.count)-\(logs.count)-\(weekPlans.compactMap(\.reviewedAt).count)-\(weekPlans.compactMap(\.startedAt).count)")
                        .screenPadding()
                }
            }
            .statusBarBackground()
            .background(Color.zBg)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $sharing) { target in ShareCardSheet(cycle: target.cycle, week: target.week) }
            .navigationDestination(for: ReviewRoute.self) { route in
                if let cycle = reviewCycle {
                    switch route {
                    case .review(let week):
                        WeekReviewView(cycle: cycle, week: week, onShowTactics: onShowTactics, onBack: { path.removeLast() }) { next in
                            if let next { path.append(.plan(next)) } else { path.removeAll() }
                        }
                    case .plan(let week):
                        WeekPlanView(cycle: cycle, week: week, onBack: { path.removeLast() }) { path.removeAll() }
                    }
                }
            }
        }
    }

    /// A planned follow-up cycle doesn't replace the running one (its Woche 13 review).
    private var reviewCycle: Cycle? {
        guard let cycles else { return allCycles.first }
        return allCycles.first { cycles.calendar(for: $0).state(on: cycles.today) != .planned } ?? allCycles.first
    }

    @ViewBuilder
    private func content(cycle: Cycle, cycles: CycleStore) -> some View {
        let cal = cycles.calendar(for: cycle)
        let state = cal.state(on: cycles.today)
        let week = cal.week(of: cycles.today)
        let agenda = (try? cycles.agenda(cycle)) ?? WeekAgenda(reviewWeek: nil, planWeek: nil)

        VStack(alignment: .leading, spacing: 0) {
            (Text("Zyklus \(cycle.number) / ").foregroundStyle(Color.zTextMuted) + Text("Review").foregroundStyle(Color.zText))
                .zText(.breadcrumb)

            if state == .week13 && agenda.reviewWeek == nil {
                let next = allCycles.first { $0.number > cycle.number }
                CycleReviewView(cycle: cycle, nextStart: next.map { cycles.calendar(for: $0).start }) { onPlanNextCycle(cycle) }
            } else {
                Text(week.map { "Woche \($0)" } ?? "Review").zText(.h1).foregroundStyle(Color.zText)
                    .padding(.top, 20).accessibilityAddTraits(.isHeader)

                if state == .planned {
                    let firstReview = cal.start.adding(days: 6, calendar: cycles.calendar)
                    Text("Woche 1 beginnt am \(cal.start.weekdayShort) \(cal.start.dayMonth) Das erste Wochenreview ist am \(firstReview.weekdayShort) \(firstReview.dayMonth)")
                        .zText(.body).foregroundStyle(Color.zTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                } else if let review = agenda.reviewWeek {
                    dueCard("Woche \(review) abschließen",
                            detail: agenda.planWeek == nil ? "Danach der Rückblick auf den ganzen Zyklus." : "Rückblick, dann die nächste Woche planen.") {
                        path.append(.review(review))
                    }
                } else if let plan = agenda.planWeek {
                    dueCard("Woche \(plan) planen", detail: "Drei Hauptziele und ggf. weitere Ziele.") {
                        path.append(.plan(plan))
                    }
                }

                if let current = try? cycles.currentWeekGoals(cycle) {
                    WeekGoalsCard(cycle: cycle, plan: current).padding(.top, 20)
                    Button("Wochenziele bearbeiten") { path.append(.plan(current.week)) }
                        .zText(.body).foregroundStyle(Color.zTextSecondary)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)
                }

                if let week, week <= cal.weeks {
                    let score = (try? cycles.weekScores(cycle: cycle, week: week))?.total.percent
                    HStack {
                        Text("Score diese Woche bis jetzt").zText(.body).foregroundStyle(Color.zTextSecondary)
                        Spacer()
                        Text(score.map { "\($0) %" } ?? "—").zText(.number).foregroundStyle(Color.zText)
                    }
                    .padding(.top, 20)
                    .accessibilityElement(children: .combine)
                    Button("Als Karte teilen") { sharing = ShareTarget(cycle: cycle, week: week) }
                        .zText(.body).foregroundStyle(Color.zTextSecondary)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)
                }

                if state != .planned {
                    pastWeeks(cycle: cycle, cycles: cycles, current: min(week ?? cal.weeks + 1, cal.weeks + 1))
                        .padding(.top, 28)
                }
            }
        }
    }

    private func dueCard(_ title: String, detail: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(detail).zText(.body).foregroundStyle(Color.zTextSecondary)
            PrimaryButton(title, action: action)
        }
        .padding(.top, 20)
    }

    private func pastWeeks(cycle: Cycle, cycles: CycleStore, current: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel("Vergangene Wochen")
            ForEach((1..<max(current, 1)).reversed(), id: \.self) { w in
                let score = (try? cycles.weekScores(cycle: cycle, week: w))?.total.percent
                let reviewed = (try? cycles.weekPlan(cycle, week: w))??.reviewedAt != nil
                Button { path.append(.review(w)) } label: {
                    HStack {
                        Text("Woche \(w)").zText(.body).foregroundStyle(Color.zText)
                        if reviewed { Text("· Rückblick").zText(.breadcrumb).foregroundStyle(Color.zTextMuted) }
                        Spacer()
                        Text(score.map { "\($0) %" } ?? "—").zText(.number).foregroundStyle(Color.zText)
                    }
                    .frame(minHeight: Metrics.touchMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
            }
        }
    }
}
