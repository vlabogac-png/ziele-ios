import SwiftUI
import ZieleCore

/// Abendreflexion: short summary, four questions, carry open items to tomorrow.
struct EveningView: View {
    let store: DayStore
    let day: DayKey
    let plan: DayPlan
    let reflection: DayReflection?
    let weekLabel: String
    let onDone: () -> Void

    @Environment(\.reminders) private var reminders
    @State private var input = ReflectionInput(good: "", grateful: "", improve: "", noteForTomorrow: "")
    @State private var carry: Set<UUID> = []
    @State private var overflow: [PlanItem] = []
    @State private var loaded = false
    @State private var error: String?

    private var summary: DaySummary { DaySummary(plan) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeader(trail: "Woche \(weekLabel) / \(day.shortWithWeekday)", current: "Reflexion",
                             title: "Wie war dein Tag?")

                HStack(spacing: 8) {
                    statTile(summary.mainDone ? "✓" : "–", "Hauptziel")
                    statTile("\(summary.done) / \(summary.total)", "erledigt")
                }
                .padding(.top, 20)

                VStack(spacing: 0) {
                    question("01 · Was war gut?", placeholder: "Was hat heute geklappt?", text: $input.good, strongTop: true)
                    question("02 · Dankbar für", placeholder: "Eine Sache reicht.", text: $input.grateful)
                    question("03 · Optimieren", placeholder: "Was mache ich morgen anders?", text: $input.improve)
                    question("04 · Notiz für morgen", placeholder: "Taucht morgen früh in der Planung auf.",
                             text: $input.noteForTomorrow)
                    Divider().overlay(Color.zBorder)
                }
                .padding(.top, 26)

                if !summary.open.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        SectionLabel("Offen · Auf morgen schieben?")
                        ForEach(summary.open, id: \.item.id) { open in
                            CheckRow(text: open.item.text, done: carryBinding(open.item.id), strikesWhenDone: false,
                                     accessibilityStates: ("wird verschoben", "bleibt"))
                        }
                    }
                    .surfaceCard()
                    .padding(.top, 16)
                }

                if !overflow.isEmpty {
                    Text("Passt morgen nicht mehr: " + overflow.map { "„\($0.text)“" }.joined(separator: ", "))
                        .zText(.body)
                        .foregroundStyle(Color.zTextSecondary)
                        .padding(.top, 16)
                }

                PrimaryButton(overflow.isEmpty ? "Tag abschließen" : "Fertig", action: close)
                    .padding(.top, 28)
                Button("Zurück zu Heute", action: onDone)
                    .font(.custom("Inter-Medium", size: 14, relativeTo: .body))
                    .foregroundStyle(Color.zTextSecondary)
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                    .padding(.top, 10)
            }
            .screenPadding()
        }
        .scrollDismissesKeyboard(.interactively)
        .statusBarBackground()
        .background(Color.zBg)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: load)
        .alert("Reflexion konnte nicht gespeichert werden", isPresented: .constant(error != nil)) {
            Button("OK") { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).zText(.stat).foregroundStyle(Color.zText)
            Text(label).zText(.breadcrumb).foregroundStyle(Color.zTextMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .overlay { RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Color.zBorder, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private func question(_ label: String, placeholder: String, text: Binding<String>, strongTop: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(label)
            TextField("", text: text, prompt: Text(placeholder).foregroundStyle(Color.zPlaceholder), axis: .vertical)
                .lineLimit(2...)
                .zText(.bodyLarge)
                .foregroundStyle(Color.zText)
                .accessibilityLabel(label)
        }
        .padding(.vertical, 16)
        .overlay(alignment: .top) {
            Rectangle().fill(strongTop ? Color.zBorderStrong : Color.zBorder).frame(height: 1)
        }
    }

    private func carryBinding(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { carry.contains(id) },
            set: { if $0 { carry.insert(id) } else { carry.remove(id) } })
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let reflection {
            input = ReflectionInput(good: reflection.good, grateful: reflection.grateful,
                                    improve: reflection.improve, noteForTomorrow: reflection.noteForTomorrow)
        }
        // First close: carry everything open. Re-opening: keep the earlier choice.
        carry = (try? store.carriedIDs(from: day)) ?? Set(summary.open.map(\.item.id))
    }

    private func close() {
        if !overflow.isEmpty {
            onDone()
            return
        }
        let notCarried: [PlanItem]
        do {
            notCarried = try store.closeDay(day, input, carry: carry)
        } catch {
            self.error = (error as? PlanError)?.message ?? error.localizedDescription
            return
        }
        Task { await reminders?.sync(store: store) }
        if notCarried.isEmpty {
            onDone()
        } else {
            overflow = notCarried
        }
    }
}
