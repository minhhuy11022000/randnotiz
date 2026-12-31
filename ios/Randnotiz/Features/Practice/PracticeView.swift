import SwiftUI

/// The kinds of practice inside the Practice tab.
enum PracticeRoute: Hashable {
    case prepositions
    case sentences
}

/// The Practice tab: one card per kind of practice (docs/plans/3-sentence-practice.md).
struct PracticeView: View {
    @Binding var path: [PracticeRoute]
    @Environment(\.services) private var services
    @State private var model: PracticeHomeModel?

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            if let model {
                PracticeStack(model: model, path: $path)
            }
        }
        .task {
            let model = model ?? PracticeHomeModel(repository: services.practice, answers: services.practiceAnswers)
            self.model = model
            await model.load()
        }
    }
}

private struct PracticeStack: View {
    @Bindable var model: PracticeHomeModel
    @Binding var path: [PracticeRoute]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    card(
                        .prepositions,
                        systemImage: "text.word.spacing",
                        title: "Prepositions",
                        summary: "Choose the right preposition and article."
                    ) {
                        prepositionHint
                    }
                    card(
                        .sentences,
                        systemImage: "square.and.pencil",
                        title: "Write sentences",
                        summary: "Use your own words from Anki. AI checks what you write."
                    ) {
                        EmptyView()
                    }
                }
                .padding(Theme.Spacing.screen)
            }
            .background(Theme.Colors.background)
            .navigationTitle("Practice")
            .navigationDestination(for: PracticeRoute.self) { route in
                switch route {
                case .prepositions: PrepositionPracticeView(model: model)
                case .sentences: SentenceHomeView(level: model.level)
                }
            }
        }
        // Both kinds of practice use the level, so the sheet belongs to the whole tab.
        .sheet(isPresented: $model.showsLevelSheet) {
            Task { await model.levelSheetClosed() }
        } content: {
            PracticeLevelSheet(current: model.level) { await model.saveLevel($0) }
        }
    }

    private func card(
        _ route: PracticeRoute,
        systemImage: String,
        title: LocalizedStringKey,
        summary: LocalizedStringKey,
        @ViewBuilder hint: () -> some View
    ) -> some View {
        NavigationLink(value: route) {
            SurfaceCard {
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: systemImage)
                        .font(.title2)
                        .foregroundStyle(Theme.Colors.accent)
                        .frame(width: 32)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(title)
                            .font(Theme.Fonts.headline)
                            .foregroundStyle(Theme.Colors.primaryText)
                        Text(summary)
                            .font(Theme.Fonts.body)
                            .foregroundStyle(Theme.Colors.secondaryText)
                        hint()
                            .font(Theme.Fonts.meta)
                            .foregroundStyle(Theme.Colors.accent)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// What to do next, once the scores are loaded.
    @ViewBuilder
    private var prepositionHint: some View {
        if model.phase == .loaded, let suggestion = model.suggestion {
            switch suggestion.reason {
            case .journal: Text("Mistakes from your journal to practise")
            case .tricky: Text("Some mistakes to look at again")
            case .startingPoint: EmptyView()
            }
        }
    }
}

#Preview {
    @Previewable @State var path: [PracticeRoute] = []
    PracticeView(path: $path)
}
