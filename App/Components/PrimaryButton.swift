import SwiftUI

/// 54 pt full-width button: filled (main action) or outlined (secondary action).
struct PrimaryButton: View {
    enum Variant { case filled, outlined }

    let title: String
    var variant: Variant = .filled
    var enabled: Bool = true
    let action: () -> Void

    init(_ title: String, variant: Variant = .filled, enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.variant = variant
        self.enabled = enabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.custom("Inter-Bold", size: 16, relativeTo: .body))
                .frame(maxWidth: .infinity, minHeight: Metrics.button)
                .foregroundStyle(foreground)
                .background(background, in: RoundedRectangle(cornerRadius: Metrics.radiusButton))
                .overlay {
                    if variant == .outlined {
                        RoundedRectangle(cornerRadius: Metrics.radiusButton)
                            .strokeBorder(enabled ? Color.zBorderStrong : Color.zBorder, lineWidth: 1.5)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: Metrics.radiusButton))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var foreground: Color {
        switch variant {
        case .filled: enabled ? .zOnFill : .zTextMuted
        case .outlined: enabled ? .zText : .zTextMuted
        }
    }

    private var background: Color {
        switch variant {
        case .filled: enabled ? .zFill : .zTrack
        case .outlined: .clear
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        PrimaryButton("Tag starten") {}
        PrimaryButton("Tag starten", enabled: false) {}
        PrimaryButton("Abend reflektieren", variant: .outlined) {}
    }
    .padding(24)
}
