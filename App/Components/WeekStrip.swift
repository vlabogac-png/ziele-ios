import SwiftUI
import ZieleCore

/// Seven day cells of the current week. Editable days can be selected to plan or catch up.
struct WeekStrip: View {
    let days: [DayKey]
    let today: DayKey
    @Binding var selected: DayKey
    let plans: [DayKey: DayPlan]
    let isEditable: (DayKey) -> Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days, id: \.self) { day in
                cell(day)
            }
        }
    }

    private func cell(_ day: DayKey) -> some View {
        let isSelected = day == selected
        let editable = isEditable(day)
        let plan = plans[day]
        let started = plan?.startedAt != nil
        let mainDone = plan?.main?.done == true
        let foreground: Color = isSelected ? .zOnFill : (editable ? .zText : .zTextMuted)

        return Button {
            selected = day
        } label: {
            VStack(spacing: 4) {
                Text(day.weekdayInitial).zText(.label)
                Text(String(day.full.prefix(2))).zText(.number)
                Circle()
                    .fill(mainDone ? foreground : Color.clear)
                    .overlay { Circle().strokeBorder(started ? foreground : Color.clear, lineWidth: 1) }
                    .frame(width: 6, height: 6)
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isSelected ? Color.zFill : Color.clear, in: RoundedRectangle(cornerRadius: Metrics.radiusChip + 4))
            .overlay {
                if day == today && !isSelected {
                    RoundedRectangle(cornerRadius: Metrics.radiusChip + 4).strokeBorder(Color.zBorderStrong, lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!editable)
        .accessibilityLabel(accessibilityText(day, started: started, mainDone: mainDone))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func accessibilityText(_ day: DayKey, started: Bool, mainDone: Bool) -> String {
        var parts = ["\(day.weekdayLong), \(day.dayMonth)"]
        if day == today { parts.append("heute") }
        parts.append(started ? "geplant" : "nicht geplant")
        if mainDone { parts.append("Hauptziel erledigt") }
        return parts.joined(separator: ", ")
    }
}
