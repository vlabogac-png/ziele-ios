import SwiftUI

/// Square checkbox: outlined box, black check mark when done (no fill).
struct Checkbox: View {
    let checked: Bool
    var size: CGFloat = Metrics.checkbox

    var body: some View {
        let radius = size < Metrics.checkbox ? Metrics.radiusChip : Metrics.radiusCheckbox
        RoundedRectangle(cornerRadius: radius)
            .fill(Color.zBg)
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(Color.zBorderStrong, lineWidth: 1.5)
            }
            .overlay {
                if checked {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.55, weight: .bold))
                        .foregroundStyle(Color.zText)
                }
            }
            .frame(width: size, height: size)
            .checkPop(trigger: checked)
    }
}

#Preview {
    HStack(spacing: 16) {
        Checkbox(checked: false)
        Checkbox(checked: true)
        Checkbox(checked: true, size: 17)
    }
    .padding(24)
}
