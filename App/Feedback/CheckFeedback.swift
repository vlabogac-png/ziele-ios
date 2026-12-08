import AVFoundation
import SwiftUI
import UIKit

/// Haptics and sound when something is ticked off (spec 2026-10-16 §7).
@MainActor
enum CheckFeedback {
    /// UserDefaults key for „Ton beim Abhaken“ (default on).
    static let soundKey = "feedback.sound"

    /// Medium impact plus the click; the last open tactic of the day gets a success haptic and the chord.
    static func checked(allDoneToday: Bool = false) {
        if allDoneToday {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            play(done)
        } else {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.8)
            play(check)
        }
    }

    /// Light impact, no sound.
    static func unchecked() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private static var soundOn: Bool {
        UserDefaults.standard.object(forKey: soundKey) as? Bool ?? true
    }

    /// Ambient + mix: respects the silent switch and never stops other apps' music.
    private static let session: Void = {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }()

    private static let check = player("check")
    private static let done = player("done")

    private static func player(_ name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "caf"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.volume = 0.6
        player.prepareToPlay()
        return player
    }

    private static func play(_ player: AVAudioPlayer?) {
        guard soundOn, let player else { return }
        _ = session
        player.currentTime = 0
        player.play()
    }
}

/// The check mark „pops“ (1.2 → 1, spring ≈ 150 ms) when it turns on, not when it turns off.
struct CheckPop: ViewModifier {
    let checked: Bool
    @State private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .onChange(of: checked) { old, new in
                guard new, !old else { return }
                scale = 1.2
                withAnimation(.spring(duration: 0.15, bounce: 0.5)) { scale = 1 }
            }
    }
}

extension View {
    func checkPop(trigger checked: Bool) -> some View { modifier(CheckPop(checked: checked)) }
}
