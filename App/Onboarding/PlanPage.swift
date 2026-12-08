import SwiftUI
import UIKit
import ZieleCore

/// „Dein Plan steht.“ – built visibly, then committed by holding the button (spec §5, last page).
struct PlanPage: View {
    @Bindable var model: OnboardingModel
    let cycles: CycleStore
    let onDone: () -> Void
    @State private var builtLines = 0
    @State private var showPlan = false

    private var lines: [String] {
        ["Vision festgehalten", "\(model.flow.goals.count) \(model.flow.goals.count == 1 ? "Ziel" : "Ziele") messbar gemacht",
         "Taktiken auf 12 Wochen verteilt", "Woche 1 vorbereitet"]
    }

    var body: some View {
        VStack(spacing: 0) {
            if showPlan {
                ScrollView { plan.padding(.horizontal, Metrics.screenX).padding(.bottom, 16) }
                HoldToCommitButton(title: "Gedrückt halten: Ich ziehe das durch") {
                    guard model.finish(cycles: cycles) else { return false }
                    onDone()
                    return true
                }
                .padding(.horizontal, Metrics.screenX)
                .padding(.bottom, 12)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(lines.indices, id: \.self) { i in
                        Text("\(lines[i]) ✓").zText(.bodyLarge).foregroundStyle(Color.zText)
                            .opacity(i < builtLines ? 1 : 0)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, Metrics.screenX)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Dein Plan wird erstellt")
            }
        }
        .task {
            for i in 1...lines.count {
                try? await Task.sleep(for: .milliseconds(350))
                withAnimation(.easeOut(duration: 0.3)) { builtLines = i }
                UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.5)
            }
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.easeOut(duration: 0.35)) { showPlan = true }
        }
    }

    private var plan: some View {
        let today = cycles.today
        let start = model.start(today: today, calendar: cycles.calendar)
        let last = CycleCalendar(start: start, calendar: cycles.calendar, weeks: cycles.cycleWeeks).lastDay
        return VStack(alignment: .leading, spacing: 0) {
            OnboardingTitle(title: "Dein Plan steht.")
            Text("„\(model.flow.vision.trimmingCharacters(in: .whitespacesAndNewlines))“")
                .zText(.bodyLarge).italic().foregroundStyle(Color.zTextSecondary).padding(.top, 6)
            VStack(spacing: 0) {
                ForEach(Array(model.flow.goals.enumerated()), id: \.offset) { i, goal in
                    HStack(alignment: .top, spacing: 12) {
                        Text(String(format: "%02d", i + 1)).zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 3)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(goal.title).zText(.goal).foregroundStyle(Color.zText)
                            Text(goal.tactics.filter(\.selected).map { "\($0.title) · \(rhythm($0.schedule))" }.joined(separator: "  ·  "))
                                .zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
                        }
                        Spacer(minLength: 8)
                        Text(goal.metrics.isEmpty ? "80 % der Tage"
                             : goal.metrics.map { "\(NumberText.string($0.target)) \($0.unit)" }.joined(separator: " · "))
                            .zText(.number).foregroundStyle(Color.zTextMuted).multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorder).frame(height: 1) }
                }
            }
            .padding(.top, 12)
            Capsule().fill(Color.zTrack).frame(height: 3)
                .overlay(alignment: .leading) { Capsule().fill(Color.zFill).frame(width: 14, height: 3) }
                .padding(.top, 16)
            HStack {
                Text(today < start ? "Heute · Startphase" : "Heute · Woche 1")
                Spacer()
                if today < start { Text("\(start.weekdayShort) \(start.dayMonth) · Woche 1"); Spacer() }
                Text("\(last.weekdayShort) \(last.dayMonth)")
            }
            .zText(.number).foregroundStyle(Color.zTextMuted).padding(.top, 6)
        }
    }

    private func rhythm(_ s: Schedule) -> String { s.kind == .perWeek ? "\(s.timesPerWeek)× / Woche" : "täglich" }
}

/// Fills while held for 1.5 s with rising haptics; releasing early resets (spec §5).
struct HoldToCommitButton: View {
    let title: String
    /// false when committing failed: the button resets so it can be held again.
    let action: () -> Bool
    @State private var progress: CGFloat = 0
    @State private var done = false
    @State private var holding: Task<Void, Never>?

    static let duration: Double = 1.5

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: Metrics.radiusButton).fill(Color.zFill)
            GeometryReader { geo in
                Rectangle().fill(Color.zTextSecondary).frame(width: geo.size.width * progress)
            }
            .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusButton))
            Text(done ? "Los geht’s ✓" : title)
                .font(.custom("Inter-Bold", size: 16, relativeTo: .body))
                .foregroundStyle(Color.zOnFill)
                .frame(maxWidth: .infinity)
        }
        .frame(height: Metrics.button)
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: Self.duration, maximumDistance: 60) {
            complete()
        } onPressingChanged: { pressing in
            pressing ? begin() : cancel()
        }
        .accessibilityElement()
        .accessibilityLabel("Ich ziehe das durch")
        .accessibilityHint("Gedrückt halten, um den Zyklus zu starten")
        .accessibilityAction { complete() }
    }

    private func begin() {
        guard !done else { return }
        withAnimation(.linear(duration: Self.duration)) { progress = 1 }
        holding = Task { @MainActor in
            let generator = UIImpactFeedbackGenerator(style: .rigid)
            for step in 1...5 {
                try? await Task.sleep(for: .seconds(Self.duration / 5))
                if Task.isCancelled { return }
                generator.impactOccurred(intensity: 0.3 + 0.7 * CGFloat(step) / 5)
            }
        }
    }

    private func cancel() {
        holding?.cancel()
        guard !done else { return }
        withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
    }

    private func complete() {
        guard !done else { return }
        holding?.cancel()
        done = true
        progress = 1
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            guard !action() else { return }
            done = false
            withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
        }
    }
}
