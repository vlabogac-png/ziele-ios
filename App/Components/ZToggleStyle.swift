import SwiftUI

/// Toggle drawn from tokens only; the system switch puts a white knob on the light `fill` in dark mode.
struct ZToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            // Label is for accessibility only; callers place their own text.
            HStack {
                Capsule()
                    .fill(configuration.isOn ? Color.zFill : Color.zTrack)
                    .frame(width: 51, height: 31)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? Color.zOnFill : Color.zTextMuted)
                            .padding(3)
                    }
                    .animation(.snappy(duration: 0.2), value: configuration.isOn)
            }
            .frame(minHeight: Metrics.touchMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}
