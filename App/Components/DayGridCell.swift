import SwiftUI

enum DayCellState: Equatable {
    case done, missed, future, inactive
}

/// One day in the 7-day tactic grid (Taktiken tab).
struct DayGridCell: View {
    let state: DayCellState
    private let size: CGFloat = 17

    var body: some View {
        Group {
            switch state {
            case .done:
                Checkbox(checked: true, size: size)
            case .missed:
                RoundedRectangle(cornerRadius: Metrics.radiusChip)
                    .strokeBorder(Color.zChipBorder, lineWidth: 1.5)
            case .future:
                RoundedRectangle(cornerRadius: Metrics.radiusChip)
                    .strokeBorder(Color.zBorder, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
            case .inactive:
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .checkPop(trigger: state == .done)
    }
}

#Preview {
    HStack(spacing: 6) {
        DayGridCell(state: .done)
        DayGridCell(state: .missed)
        DayGridCell(state: .future)
        DayGridCell(state: .inactive)
    }
    .padding(24)
}
