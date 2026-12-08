import SwiftUI
import ZieleCore

/// „Was willst du in 12 Wochen schaffen?“ – up to 3, nothing preselected (spec §5.2).
struct GoalsPage: View {
    @Bindable var model: OnboardingModel
    @State private var customTitle = ""
    @State private var addingCustom = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                OnboardingTitle(title: "Was willst du in 12 Wochen schaffen?", help: "Höchstens 3 Ziele. Weniger ist mehr.")

                VStack(spacing: 10) {
                    ForEach(Array(model.flow.goals.enumerated()), id: \.offset) { i, goal in
                        HStack(spacing: 12) {
                            Text(String(format: "%02d", i + 1)).zText(.number).foregroundStyle(Color.zTextMuted)
                            Text(goal.title).zText(.goal).foregroundStyle(Color.zText)
                            Spacer()
                            Button { model.removeGoal(at: i) } label: {
                                Image(systemName: "xmark").frame(width: Metrics.touchMin, height: Metrics.touchMin)
                            }
                            .foregroundStyle(Color.zTextMuted)
                            .accessibilityLabel("\(goal.title) entfernen")
                        }
                        .padding(.leading, 16)
                        .background(Color.zSurface, in: RoundedRectangle(cornerRadius: Metrics.radiusCard))
                    }
                }
                .padding(.top, 14)

                SectionLabel("Passend zu deiner Vision").padding(.top, 22)
                if model.isLoading {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Vorschläge werden erstellt …").zText(.body).foregroundStyle(Color.zTextMuted)
                    }
                    .frame(minHeight: Metrics.touchMin)
                }
                let open = model.matching.filter { !model.isChosen($0) }
                if open.isEmpty && !model.isLoading {
                    Text(model.matching.isEmpty ? "Wähl in der Vision ein paar Ideen, dann kommen hier passende Vorschläge." : "Alle Vorschläge gewählt.")
                        .zText(.body).foregroundStyle(Color.zTextSecondary).padding(.top, 8)
                }
                ForEach(open) { suggestion in addRow(suggestion) }

                let others = model.more.filter { !model.isChosen($0) }
                if !others.isEmpty {
                    SectionLabel("Weitere Ideen").padding(.top, 20)
                    ForEach(others) { suggestion in addRow(suggestion) }
                }

                Button { addingCustom = true } label: {
                    HStack(spacing: 12) {
                        plusBox
                        Text("Eigenes Ziel schreiben").zText(.body).foregroundStyle(Color.zTextSecondary)
                        Spacer()
                    }
                    .frame(minHeight: Metrics.touchMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
            .padding(.horizontal, Metrics.screenX)
            .padding(.bottom, 24)
        }
        .alert("Eigenes Ziel", isPresented: $addingCustom) {
            TextField("z. B. Halbmarathon laufen", text: $customTitle)
            Button("Hinzufügen") { model.addCustomGoal(customTitle); customTitle = "" }
            Button("Abbrechen", role: .cancel) { customTitle = "" }
        }
    }

    private func addRow(_ suggestion: GoalSuggestion) -> some View {
        Button { model.choose(suggestion) } label: {
            HStack(spacing: 12) {
                plusBox
                VStack(alignment: .leading, spacing: 2) {
                    Text(suggestion.goal.title).zText(.body).foregroundStyle(Color.zText)
                    if let fits = suggestion.fits {
                        Text("passt zu „\(fits)“").zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 10)
            .frame(minHeight: Metrics.touchMin)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Rectangle().fill(Color.zBorder).frame(height: 1) }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Als Ziel wählen")
    }

    private var plusBox: some View {
        Image(systemName: "plus")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color.zTextSecondary)
            .frame(width: 26, height: 26)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.zChipBorder, lineWidth: 1.5))
    }
}
