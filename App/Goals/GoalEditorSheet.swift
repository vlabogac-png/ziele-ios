import SwiftUI
import ZieleCore

/// Add or edit a goal and its Kennzahlen (max 3).
struct GoalEditorSheet: View {
    let cycle: Cycle
    let goal: Goal?

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var metrics: [Metric] = []
    @State private var error: String?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(goal == nil ? "Neues Ziel" : "Ziel").zText(.h1).foregroundStyle(Color.zText)
                    SectionLabel("Titel").padding(.top, 24)
                    TextField("", text: $title, prompt: Text("z. B. 90 Posts").foregroundStyle(Color.zPlaceholder))
                        .zText(.goal).foregroundStyle(Color.zText)
                        .frame(minHeight: Metrics.touchMin)
                        .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }

                    SectionLabel("Kennzahlen", trailing: "\(metrics.count) / \(CycleLimits.metricsPerGoal)").padding(.top, 24)
                    ForEach($metrics) { $metric in
                        let id = metric.id
                        MetricFields(metric: $metric, tacticOptions: tacticOptions,
                                     onRemove: metrics.count > 1 ? { metrics.removeAll { $0.id == id } } : nil)
                    }
                    if metrics.count < CycleLimits.metricsPerGoal {
                        Button("+ Kennzahl") { metrics.append(.empty) }
                            .zText(.body).foregroundStyle(Color.zText).frame(minHeight: Metrics.touchMin)
                    }

                    PrimaryButton("Speichern", enabled: !title.trimmingCharacters(in: .whitespaces).isEmpty, action: save)
                        .padding(.top, 24)
                    if let goal, canDelete(goal) {
                        Button("Ziel löschen") {
                            do { try cycles?.deleteGoal(goal); dismiss() } catch { self.error = (error as? CycleError)?.message }
                        }
                        .zText(.body).foregroundStyle(Color.zTextSecondary)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                        .padding(.top, 10)
                    }
                }
                .padding(.horizontal, Metrics.screenX)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
            .background(Color.zBg)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() }.foregroundStyle(Color.zText) }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            title = goal?.title ?? ""
            metrics = goal?.metrics ?? [.empty]
        }
        .alert("Nicht möglich", isPresented: .constant(error != nil)) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }

    private var tacticOptions: [TacticOption] {
        guard let goal, let cycles else { return [] }
        return ((try? cycles.tactics(of: goal, includeEnded: true)) ?? []).map { TacticOption(id: $0.uid, title: $0.title) }
    }

    private func canDelete(_ goal: Goal) -> Bool {
        guard let cycles else { return false }
        return ((try? cycles.tactics(of: goal, includeEnded: true)) ?? []).allSatisfy { ((try? cycles.logs(of: $0)) ?? []).isEmpty }
    }

    private func save() {
        guard let cycles else { return }
        do {
            if let goal {
                try cycles.updateGoal(goal, title: title, metrics: metrics)
            } else {
                _ = try cycles.addGoal(title: title, metrics: metrics, to: cycle)
            }
            dismiss()
        } catch {
            self.error = (error as? CycleError)?.message ?? error.localizedDescription
        }
    }
}

/// Edit the cycle's vision.
struct VisionEditorSheet: View {
    let cycle: Cycle

    @Environment(\.cycleStore) private var cycles
    @Environment(\.dismiss) private var dismiss
    @State private var vision = ""
    @State private var threeYear = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                Text("Vision").zText(.h1).foregroundStyle(Color.zText)
                SectionLabel("Wofür machst du das?").padding(.top, 24)
                TextField("", text: $vision, prompt: Text("Wo willst du langfristig hin?").foregroundStyle(Color.zPlaceholder), axis: .vertical)
                    .lineLimit(3...)
                    .zText(.bodyLarge).foregroundStyle(Color.zText)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                SectionLabel("In 3 Jahren (optional)").padding(.top, 20)
                TextField("", text: $threeYear, prompt: Text("Wie sieht dein Leben dann aus?").foregroundStyle(Color.zPlaceholder), axis: .vertical)
                    .lineLimit(2...)
                    .zText(.bodyLarge).foregroundStyle(Color.zText)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Divider().overlay(Color.zBorder) }
                PrimaryButton("Speichern") {
                    try? cycles?.updateVision(cycle, vision: vision, threeYear: threeYear)
                    dismiss()
                }
                .padding(.top, 24)
                Spacer()
            }
            .padding(.horizontal, Metrics.screenX)
            .padding(.top, 24)
            .background(Color.zBg)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() }.foregroundStyle(Color.zText) }
            }
        }
        .onAppear {
            vision = cycle.vision
            threeYear = cycle.threeYearVision
        }
    }
}
