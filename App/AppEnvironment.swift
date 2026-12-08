import SwiftUI
import ZieleCore

extension EnvironmentValues {
    @Entry var dayStore: DayStore? = nil
    @Entry var cycleStore: CycleStore? = nil
    @Entry var reminders: ReminderScheduler? = nil
}

/// Shared vertical rhythm for the day screens.
extension View {
    func screenPadding() -> some View {
        padding(.horizontal, Metrics.screenX)
            .padding(.top, Metrics.screenTop - 40) // ScrollView already sits below the status bar
            .padding(.bottom, 32)
    }

    /// Opaque status-bar strip so scrolled content doesn't run under the clock (nav bar is hidden).
    func statusBarBackground() -> some View {
        overlay(alignment: .top) {
            Color.zBg.ignoresSafeArea(edges: .top).frame(height: 0)
        }
    }

    /// The 1.5 pt outlined card used for the Hauptziel.
    func outlinedCard() -> some View {
        padding(.vertical, 14)
            .padding(.horizontal, Metrics.cardPadding)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Color.zBorderStrong, lineWidth: 1.5)
            }
    }

    /// The surface card ("Blick auf die Woche", notes).
    func surfaceCard() -> some View {
        padding(.vertical, 14)
            .padding(.horizontal, Metrics.cardPadding)
            .background(Color.zSurface, in: RoundedRectangle(cornerRadius: Metrics.radiusCard))
    }
}

/// UserDefaults keys for settings that exist only in test (debug) builds.
enum DebugKeys {
    /// Every cycle lasts 2 instead of 12 weeks; read once at launch.
    static let testCycle = "debug.testCycle"
}
