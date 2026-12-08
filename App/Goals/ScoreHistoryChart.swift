import SwiftUI

/// W1–W12 bars with a dashed 85 % line; current week lighter; weeks without data as stubs.
struct ScoreHistoryChart: View {
    let weekTotals: [Int?]
    let currentWeek: Int
    private let height: CGFloat = 90

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(weekTotals.indices, id: \.self) { i in
                        bar(i)
                    }
                }
                Rectangle()
                    .stroke(Color.zTextMuted, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(height: 0.5)
                    .offset(y: -height * 0.85)
                    .accessibilityHidden(true)
            }
            .frame(height: height, alignment: .bottom)
            .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }

            HStack(spacing: 6) {
                ForEach(weekTotals.indices, id: \.self) { i in
                    Text("\(i + 1)").font(ZStyle.label.font).foregroundStyle(Color.zTextMuted).frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func bar(_ i: Int) -> some View {
        let value = weekTotals[i]
        return RoundedRectangle(cornerRadius: 2)
            .fill(value == nil ? Color.zTrack : Color.zFill)
            .opacity(i + 1 == currentWeek ? 0.45 : 1)
            .frame(maxWidth: .infinity)
            .frame(height: value.map { max(4, height * CGFloat($0) / 100) } ?? 4)
            .accessibilityElement()
            .accessibilityLabel("Woche \(i + 1)")
            .accessibilityValue(value.map { "\($0) Prozent" } ?? "keine Daten")
    }
}
