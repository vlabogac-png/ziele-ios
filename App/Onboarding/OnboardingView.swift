import SwiftUI
import ZieleCore

/// Full-screen guided setup of a new cycle (spec 2026-10-16 §5, prototype v4).
struct OnboardingView: View {
    let cycles: CycleStore
    var onCancel: (() -> Void)?
    let onDone: () -> Void

    @State private var model: OnboardingModel

    init(cycles: CycleStore, isFollowUp: Bool, vision: String = "", threeYear: String = "", start: DayKey? = nil,
         onCancel: (() -> Void)? = nil, onDone: @escaping () -> Void) {
        self.cycles = cycles
        self.onCancel = onCancel
        self.onDone = onDone
        _model = State(initialValue: OnboardingModel(isFollowUp: isFollowUp, vision: vision, threeYear: threeYear, start: start))
    }

    var body: some View {
        VStack(spacing: 0) {
            if let step = model.flow.stepNumber(of: model.page) { topBar(step: step) }
            Group {
                switch model.page {
                case .welcome: WelcomePage(cycles: cycles, onSeeded: onDone)
                case .vision: VisionPage(model: model)
                case .goals: GoalsPage(model: model)
                case .goal(let i): GoalPage(model: model, index: i)
                case .plan: PlanPage(model: model, cycles: cycles, onDone: onDone)
                }
            }
            .id(model.page)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            .frame(maxHeight: .infinity, alignment: .top)

            bottomBar
        }
        .animation(.easeOut(duration: 0.3), value: model.page)
        .background(Color.zBg)
        .alert("Nicht möglich", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }

    private func topBar(step: Int) -> some View {
        HStack(spacing: 12) {
            Button { model.back() } label: {
                Image(systemName: "chevron.left").font(.system(size: 18, weight: .medium))
                    .frame(width: Metrics.touchMin, height: Metrics.touchMin)
            }
            .foregroundStyle(Color.zTextMuted)
            .disabled(model.page == model.flow.pages.first)
            .opacity(model.page == model.flow.pages.first ? 0 : 1)
            .accessibilityLabel("Zurück")
            HStack(spacing: 5) {
                ForEach(1...model.flow.countedTotal, id: \.self) { i in
                    Capsule().fill(i <= step ? Color.zFill : Color.zTrack).frame(height: 4)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Schritt \(step) von \(model.flow.countedTotal)")
            Text("\(step) / \(model.flow.countedTotal)").zText(.number).foregroundStyle(Color.zTextMuted)
        }
        .padding(.horizontal, Metrics.screenX - 12)
        .padding(.trailing, 12)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var bottomBar: some View {
        if model.page != .plan {
            VStack(spacing: 4) {
                PrimaryButton(primaryTitle, enabled: model.canContinue) { model.next() }
                if let onCancel, model.page == model.flow.pages.first {
                    Button("Abbrechen", action: onCancel)
                        .zText(.body).foregroundStyle(Color.zTextSecondary)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                }
            }
            .padding(.horizontal, Metrics.screenX)
            .padding(.bottom, 12)
        }
    }

    private var primaryTitle: String {
        switch model.page {
        case .welcome: "Los geht’s"
        case .goal(let i): i + 1 < model.flow.goals.count ? "Nächstes Ziel" : "Plan erstellen"
        default: "Weiter"
        }
    }
}

/// Large page title plus help line, as on every onboarding page.
struct OnboardingTitle: View {
    let title: String
    var help: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).zText(.h1).foregroundStyle(Color.zText).accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            if let help { Text(help).zText(.bodyLarge).foregroundStyle(Color.zTextSecondary).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.top, 18)
    }
}

/// Rounded outline chip; filled when selected.
struct ChoiceChip: View {
    let title: String
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .zText(.body)
                .foregroundStyle(selected ? Color.zOnFill : Color.zText)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(selected ? Color.zFill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? Color.zFill : Color.zChipBorder, lineWidth: 1.5))
                .frame(minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Simple wrapping layout for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /// Chips already carry a 44 pt touch frame, so rows need no extra gap.
    var lineSpacing: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += rowHeight + lineSpacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowHeight + lineSpacing; rowHeight = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
