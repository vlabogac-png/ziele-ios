import SwiftUI
import ZieleCore

/// One tactic: title + rhythm caption, Mo–So cells, week percent.
struct TacticGridRow: View {
    let tactic: Tactic
    let window: WeekWindow
    let cycle: Cycle
    var showCells = true
    /// Changes whenever logs or tactics change, so the row re-renders while keeping its identity.
    var version = ""
    let weekPercent: Int?
    let cyclePercent: Int?
    let onEdit: () -> Void

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dayStore) private var days
    @State private var valueDay: ValueDay?

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tactic.title).zText(.body).foregroundStyle(Color.zText).multilineTextAlignment(.leading)
                    Text(caption).font(ZStyle.label.font).foregroundStyle(Color.zTextMuted)
                }
                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Taktik bearbeiten")

            if showCells {
                ForEach(window.days, id: \.self) { day in
                    cell(day)
                }
            }
            Text(weekPercent.map(String.init) ?? "—")
                .zText(.number)
                .foregroundStyle(Color.zText)
                .frame(width: 40, alignment: .trailing)
                .accessibilityLabel("Woche \(weekPercent.map { "\($0) Prozent" } ?? "keine Daten")")
        }
        .padding(.vertical, 4)
        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
        .sheet(item: $valueDay) { item in
            ValueEntrySheet(tactic: tactic, day: item.day).presentationDetents([.height(320)])
        }
    }

    private func cell(_ day: DayKey) -> some View {
        let state = cellState(day)
        let editable = cycles?.isEditable(day) == true && state != .inactive && state != .future
        return Button {
            guard editable, let cycles, let days else { return }
            if tactic.kind == .value {
                valueDay = ValueDay(day: day)
            } else {
                try? CompletionSync.setTactic(state != .done, tactic: tactic, on: day, days: days, cycles: cycles)
                state != .done ? CheckFeedback.checked() : CheckFeedback.unchecked()
            }
        } label: {
            DayGridCell(state: state)
                .frame(width: 18, height: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!editable)
        .accessibilityLabel("\(day.weekdayLong), \(day.dayMonth)")
        .accessibilityValue(accessibility(state))
    }

    private func cellState(_ day: DayKey) -> DayCellState {
        guard let cycles, cycles.isActive(tactic, on: day) else { return .inactive }
        if (try? cycles.isDone(tactic, on: day)) == true { return .done }
        return day > cycles.today ? .future : .missed
    }

    private func accessibility(_ state: DayCellState) -> String {
        switch state {
        case .done: "erledigt"
        case .missed: "offen"
        case .future: "kommt noch"
        case .inactive: "nicht aktiv"
        }
    }

    private var caption: String {
        guard let cycles, let period = cycles.period(of: tactic, on: cycles.today) ?? tactic.periods.last else { return "" }
        let cycleText = cyclePercent.map { " · Zyklus \($0) %" } ?? ""
        switch period.schedule.kind {
        case .daily:
            return "täglich" + cycleText
        case .perWeek:
            let x = period.schedule.timesPerWeek
            let done = window.days.filter { (try? cycles.isDone(tactic, on: $0)) == true }.count
            return "\(x)× / Woche · \(min(done, x)) von \(x)"
        case .once:
            return "einmalig · Woche \(period.schedule.dueWeek)"
        }
    }
}

struct ValueDay: Identifiable {
    let day: DayKey
    var id: String { day.rawValue }
}
