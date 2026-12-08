import SwiftUI

/// Thin progress bar on the track color.
struct ProgressLine: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.zTrack)
                Capsule().fill(Color.zFill)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: Metrics.progressBar)
        .accessibilityHidden(true)
    }
}

#Preview {
    ProgressLine(fraction: 0.5).padding(24)
}
