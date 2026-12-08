import CoreTransferable
import SwiftUI
import ZieleCore

/// Content of the 9:16 share card: score, Wochenziele, Ziele, Taktik-Raster. Natural height;
/// `ShareCardRenderer` fits it into 405 × 720 pt.
struct ShareCardContent: View {
    let card: ShareCard

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            (Text("Zyklus \(card.cycleNumber) / ").foregroundStyle(Color.zTextMuted)
             + Text("Woche \(card.week)").foregroundStyle(Color.zText))
                .zText(.breadcrumb)
            Text(card.score.map { "\($0) %" } ?? "—")
                .zText(.display).foregroundStyle(Color.zText)
                .padding(.top, 12)
            Text((card.won ? "Woche gewonnen" : "Score · Ziel ≥ 85 %") + (card.running ? " · bis heute" : ""))
                .zText(.body).foregroundStyle(Color.zTextSecondary)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 4) {
                meta("Zeitraum", card.period)
                meta("Fortschritt", "Tag \(card.dayIndex) / \(card.cycleDays)")
            }
            .padding(.top, 10)
            Rectangle().fill(Color.zBorderStrong).frame(height: 1).padding(.top, 14)

            if !card.weekGoals.isEmpty { weekGoals.padding(.top, 12) }
            if !card.goals.isEmpty { goals.padding(.top, 12) }
            if !card.tactics.isEmpty { tactics.padding(.top, 12) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func meta(_ label: String, _ value: String) -> some View {
        HStack(spacing: 0) {
            Text(label).zText(.breadcrumb).foregroundStyle(Color.zTextMuted).frame(width: 92, alignment: .leading)
            Text(value).zText(.number).foregroundStyle(Color.zText)
        }
    }

    private var weekGoals: some View {
        VStack(alignment: .leading, spacing: 5) {
            SectionLabel("Wochenziele", trailing: "\(card.weekGoals.filter(\.done).count) / \(card.weekGoals.count)")
            ForEach(card.weekGoals.indices, id: \.self) { i in
                let goal = card.weekGoals[i]
                HStack(spacing: 10) {
                    Checkbox(checked: goal.done, size: 15)
                    Text(goal.text)
                        .zText(goal.main ? .goal : .body)
                        .strikethrough(goal.done)
                        .foregroundStyle(goal.done ? Color.zTextMuted : Color.zText)
                        .lineLimit(1)
                }
            }
        }
    }

    private var goals: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Ziele")
            ForEach(card.goals.indices, id: \.self) { i in
                let goal = card.goals[i]
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(goal.title).zText(.goal).foregroundStyle(Color.zText).lineLimit(1)
                        Spacer(minLength: 8)
                        if goal.metrics.count == 1 { Text(metricText(goal.metrics[0])).zText(.number).foregroundStyle(Color.zText) }
                    }
                    if goal.metrics.count > 1 {
                        ForEach(goal.metrics.indices, id: \.self) { m in
                            HStack {
                                Text(goal.metrics[m].title).zText(.breadcrumb).foregroundStyle(Color.zTextSecondary)
                                Spacer(minLength: 8)
                                Text(metricText(goal.metrics[m])).zText(.number).foregroundStyle(Color.zText)
                            }
                        }
                    }
                }
            }
        }
    }

    private func metricText(_ m: ShareMetric) -> String {
        NumberText.value(m.current, target: m.target, unit: m.unit) + (m.met ? " ✓" : "")
    }

    private var tactics: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel("Taktiken", trailing: card.score.map { "\($0) %" })
            HStack(spacing: 5) {
                Spacer(minLength: 0)
                ForEach(Array(["M", "D", "M", "D", "F", "S", "S"].enumerated()), id: \.offset) { _, letter in
                    Text(letter).zText(.number).foregroundStyle(Color.zTextMuted).frame(width: 15)
                }
                Spacer().frame(width: 46)
            }
            ForEach(card.tactics.indices, id: \.self) { i in
                let row = card.tactics[i]
                HStack(spacing: 5) {
                    Text(row.title).zText(.breadcrumb).foregroundStyle(Color.zText).lineLimit(1)
                    Spacer(minLength: 6)
                    ForEach(row.cells.indices, id: \.self) { d in cell(row.cells[d]) }
                    Text(row.percent.map { "\($0) %" } ?? "—")
                        .zText(.number).foregroundStyle(Color.zText)
                        .frame(width: 46, alignment: .trailing)
                }
            }
            if card.hiddenTactics > 0 {
                Text("+ \(card.hiddenTactics) weitere").zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
            }
        }
    }

    @ViewBuilder
    private func cell(_ state: ShareCell) -> some View {
        switch state {
        case .done: Checkbox(checked: true, size: 15)
        case .open:
            RoundedRectangle(cornerRadius: Metrics.radiusChip).strokeBorder(Color.zChipBorder, lineWidth: 1.5)
                .frame(width: 15, height: 15)
        case .future:
            RoundedRectangle(cornerRadius: Metrics.radiusChip)
                .strokeBorder(Color.zBorder, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                .frame(width: 15, height: 15)
        case .inactive: Color.clear.frame(width: 15, height: 15)
        }
    }
}

/// The whole 405 × 720 pt card: content scaled down only when it doesn't fit, footer at the bottom.
struct ShareCardView: View {
    let card: ShareCard
    /// ≤ 1; from `ShareCardRenderer.fitScale`.
    var contentScale: CGFloat = 1

    static let size = CGSize(width: 405, height: 720)
    /// Top and bottom stay clear of the Instagram story overlays (profile row, reply field ≈ 250 px each).
    static let padding = EdgeInsets(top: 96, leading: 32, bottom: 104, trailing: 32)
    static let footerHeight: CGFloat = 36
    static var contentWidth: CGFloat { size.width - padding.leading - padding.trailing }
    static var contentHeight: CGFloat { size.height - padding.top - padding.bottom - footerHeight }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShareCardContent(card: card)
                .frame(width: Self.contentWidth / contentScale, alignment: .topLeading)
                .scaleEffect(contentScale, anchor: .topLeading)
                .frame(width: Self.contentWidth, height: Self.contentHeight, alignment: .topLeading)
            Spacer(minLength: 0)
            HStack {
                Text(card.handle).textCase(nil).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 12)
                Text("Ziele · 12-Week-Year").fixedSize().layoutPriority(1)
            }
            .zText(.label)
            .foregroundStyle(Color.zTextMuted)
            .frame(height: Self.footerHeight, alignment: .bottom)
        }
        .padding(Self.padding)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color.zBg)
    }
}

@MainActor
enum ShareCardRenderer {
    /// 1080 × 1920 px.
    static let scale: CGFloat = 8.0 / 3.0

    /// Below this the text gets too small for a story; tactics are cut instead („+ n weitere“).
    static let minContentScale: CGFloat = 0.75

    static func image(_ card: ShareCard, scheme: ColorScheme) -> UIImage? {
        var card = card
        var fit = fitScale(card, scheme: scheme)
        while fit < minContentScale, card.tactics.count > 3 {
            card = card.limitingTactics(to: card.tactics.count - 1)
            fit = fitScale(card, scheme: scheme)
        }
        let renderer = ImageRenderer(content: fixed(ShareCardView(card: card, contentScale: fit), scheme))
        renderer.scale = scale
        return renderer.uiImage
    }

    /// Shrinks the content uniformly when its natural height exceeds the card.
    static func fitScale(_ card: ShareCard, scheme: ColorScheme) -> CGFloat {
        let measure = ImageRenderer(content: fixed(ShareCardContent(card: card).frame(width: ShareCardView.contentWidth), scheme))
        measure.scale = 1
        guard let height = measure.uiImage?.size.height, height > ShareCardView.contentHeight else { return 1 }
        return ShareCardView.contentHeight / height
    }

    private static func fixed(_ view: some View, _ scheme: ColorScheme) -> some View {
        view.environment(\.colorScheme, scheme).environment(\.dynamicTypeSize, .large)
    }
}

/// The PNG that is shared, so Photos and Instagram get the full 1080 × 1920 px.
struct ShareCardImage: Transferable {
    let png: Data

    init?(_ image: UIImage) {
        guard let png = image.pngData() else { return nil }
        self.png = png
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
    }
}
