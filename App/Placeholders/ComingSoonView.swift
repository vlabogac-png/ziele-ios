import SwiftUI

struct ComingSoonView: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .zText(.h1)
                .foregroundStyle(Color.zText)
            Text("Kommt in einer späteren Phase.")
                .zText(.body)
                .foregroundStyle(Color.zTextMuted)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.screenX)
        .padding(.top, Metrics.screenTop)
        .background(Color.zBg)
    }
}
