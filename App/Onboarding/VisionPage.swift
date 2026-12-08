import SwiftUI
import ZieleCore

/// „Wo willst du in 3 Jahren stehen?“ with 12 ideas to tap (spec §5.1).
struct VisionPage: View {
    @Bindable var model: OnboardingModel
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                OnboardingTitle(title: "Wo willst du in 3 Jahren stehen?", help: "Kein Ziel, ein Bild. Wofür machst du das alles?")
                TextField("", text: $model.flow.vision, prompt: Text("Ich bin …").foregroundStyle(Color.zPlaceholder), axis: .vertical)
                    .lineLimit(2...6)
                    .zText(.bodyLarge).foregroundStyle(Color.zText)
                    .focused($focused)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorderStrong).frame(height: 1.5) }
                    .padding(.top, 20)
                    .accessibilityLabel("Vision")
                SectionLabel("Ideen zum Antippen").padding(.top, 18)
                FlowLayout {
                    ForEach(OnboardingCatalog.visionIdeas, id: \.self) { idea in
                        ChoiceChip(title: idea, selected: model.flow.pickedIdeas.contains(idea)) { model.toggleIdea(idea) }
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, Metrics.screenX)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
