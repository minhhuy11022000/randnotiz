import SwiftUI

/// The questions of one pair that the learner missed, with their answer, the right one and the
/// explanation. Only for reading: nothing here is asked again.
struct MissedPairView: View {
    let missed: MissedPair

    @Environment(\.services) private var services
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()
    /// `nil` while loading.
    @State private var questions: [UUID: PracticeQuestion]?
    @State private var loadFailed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: missed.pair.name)
                        .font(Theme.Fonts.headline)
                        .foregroundStyle(Theme.Colors.primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: PracticeSyllabus.shared.name(of: missed.pair.topic, in: language))
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }

                if let questions {
                    ForEach(missed.mistakes) { mistake in
                        if let question = questions[mistake.questionID] {
                            card(mistake, question: question)
                        }
                    }
                } else if loadFailed {
                    GentleMessage(systemImage: "cloud", message: "Couldn't load your practice. Check your connection and try again.")
                    Button("Try again") { Task { await load() } }
                        .buttonStyle(.randnotizSecondary)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Colors.background)
        .navigationTitle("Your mistakes")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func card(_ mistake: PracticeResult, question: PracticeQuestion) -> some View {
        let item = PracticeRound.Item(
            question: question,
            chosenPreposition: mistake.chosenPreposition,
            chosenDeterminer: mistake.chosenDeterminer
        )
        return VStack(alignment: .leading, spacing: 8) {
            Text(mistake.answeredAt, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(Theme.Fonts.caption)
                .foregroundStyle(Theme.Colors.secondaryText)
            SurfaceCard {
                VStack(alignment: .leading, spacing: 8) {
                    PracticeSentence(item: item, size: 18)
                        // The spoken sentence has only the right words.
                        .accessibilityValue(Text("Your answer: \(item.chosenText ?? ""). Right answer: \(question.answerText)."))
                    PracticeExplanationText(question: question)
                }
            }
        }
    }

    private func load() async {
        guard questions == nil else { return }
        loadFailed = false
        do {
            let loaded = try await services.practice.practiceQuestions(ids: missed.mistakes.map(\.questionID))
            questions = Dictionary(loaded.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            if !Task.isCancelled { loadFailed = true }
        }
    }
}

#Preview {
    let question = MockPracticeData.questions[8]
    NavigationStack {
        MissedPairView(missed: MissedPair(
            pair: PracticePair(topic: question.topic, preposition: question.preposition, verbPhrase: question.verbPhrase),
            missed: 1,
            answered: 2,
            mistakes: [PracticeResult(
                id: UUID(), questionID: question.id, topic: question.topic, preposition: question.preposition,
                verbPhrase: question.verbPhrase, chosenPreposition: "für", chosenDeterminer: "den",
                isCorrect: false, isRetry: false, answeredAt: .now
            )]
        ))
    }
}
