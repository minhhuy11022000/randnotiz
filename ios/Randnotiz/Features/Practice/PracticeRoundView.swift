import SwiftUI

/// The full-screen round: the questions, then the result (docs/practice-screens.md, P3 and P5).
struct PracticeRoundView: View {
    let session: PracticeSession

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            if let item = session.round.current {
                PracticeQuestionView(session: session, item: item)
            } else {
                PracticeResultView(session: session)
            }
        }
    }
}

private struct PracticeQuestionView: View {
    let session: PracticeSession
    let item: PracticeRound.Item

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()
    @State private var showsReport = false

    private var round: PracticeRound { session.round }
    private var usesLargeText: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    question
                    if usesLargeText { answerArea }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            // A new question starts at the top again.
            .id(item.question.id)
            VStack(spacing: 8) {
                if !usesLargeText { answerArea }
                if item.step == .finished { nextButton }
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: item.step)
        .onChange(of: item.step) { _, step in announce(step) }
        .sheet(isPresented: $showsReport) {
            PracticeReportSheet(question: item.question) { await session.report($0) }
        }
    }

    // MARK: Top

    private var topBar: some View {
        VStack(spacing: 8) {
            ZStack {
                Text("\(round.index + 1) of \(round.items.count)")
                    .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.secondaryText)
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .foregroundStyle(Theme.Colors.primaryText)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Close"))
                    Spacer()
                }
                // Lines the icon up with the text below it.
                .padding(.leading, -12)
            }
            progressLine
        }
        .padding(.horizontal, Theme.Spacing.screen)
    }

    private var progressLine: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.mutedSurface)
                Capsule()
                    .fill(Theme.Colors.accent)
                    .frame(width: geometry.size.width * CGFloat(round.index + 1) / CGFloat(max(round.items.count, 1)))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 12) {
            PracticeTopicName(choice: .topic(item.question.topic))
                .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                .foregroundStyle(Theme.Colors.secondaryText)
            PracticeSentence(item: item)
            Text(verbatim: item.question.nounBase)
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Answers

    @ViewBuilder
    private var answerArea: some View {
        switch item.step {
        case .preposition:
            options("Choose the preposition", item.prepositionOptions, columns: 2) { session.choosePreposition($0) }
        case .determiner:
            // Whether the preposition was right shows only once both words are chosen.
            options("Choose the article", item.determinerOptions, columns: 3) { session.chooseDeterminer($0) }
        case .finished:
            VStack(spacing: 4) {
                explanationCard
                reportLink
            }
        }
    }

    private func options(
        _ title: LocalizedStringKey,
        _ options: [String],
        columns: Int,
        choose: @escaping (String) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                .foregroundStyle(Theme.Colors.secondaryText)
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: usesLargeText ? 1 : columns),
                spacing: 12
            ) {
                ForEach(options, id: \.self) { option in
                    Button {
                        choose(option)
                    } label: {
                        Text(german(option))
                    }
                    .buttonStyle(PracticeAnswerButtonStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var explanationCard: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(item.isCorrect ? "Richtig!" : "Not quite")
                        .foregroundStyle(Theme.Colors.primaryText)
                } icon: {
                    Image(systemName: item.isCorrect ? "checkmark.circle" : "pencil")
                        .foregroundStyle(item.isCorrect ? Theme.Colors.accent : Theme.Colors.secondaryText)
                }
                .font(Theme.Fonts.sectionTitle)
                if !item.isCorrect {
                    PracticeAnswerChange(item: item)
                }
                PracticeExplanationText(question: item.question)
            }
        }
    }

    @ViewBuilder
    private var reportLink: some View {
        Group {
            if item.isReported {
                Label("Reported. Thank you!", systemImage: "checkmark")
                    .frame(minHeight: 44)
            } else {
                Button {
                    showsReport = true
                } label: {
                    Label("Report a problem", systemImage: "flag")
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
        .foregroundStyle(Theme.Colors.secondaryText)
    }

    private var nextButton: some View {
        Button(round.isLastQuestion ? "See result" : "Next") { session.advance() }
            .buttonStyle(.randnotizPrimary)
    }

    // MARK: VoiceOver

    private func announce(_ step: PracticeRound.Step) {
        switch step {
        case .preposition:
            // The next question. The sentence itself is read when the learner reaches it.
            return
        case .determiner:
            AccessibilityNotification.Announcement(language.localized("Choose the article")).post()
            return
        case .finished:
            break
        }
        var message = AttributedString(language.localized(item.isCorrect ? "Correct" : "Not quite") + ". ")
        if !item.isCorrect {
            message += german(item.question.answerText)
            message += AttributedString(" " + language.localized("fits here"))
        }
        AccessibilityNotification.Announcement(message).post()
    }

    private func german(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        result.languageIdentifier = "de"
        return result
    }
}

/// What the phrase means, the rule behind the answer and, on request, the whole sentence.
/// Needs a stack around it.
struct PracticeExplanationText: View {
    let question: PracticeQuestion
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        if let meaning = PracticeExplanation.meaning(of: question, in: language) {
            // The meaning can be German too, so only the weight sets the phrase apart.
            (Text(verbatim: meaning.phrase + ": ").font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                + Text(verbatim: meaning.meaning).font(Theme.Fonts.body))
                .foregroundStyle(Theme.Colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        ForEach(PracticeExplanation.lines(for: question, in: language), id: \.self) { line in
            Text(verbatim: line)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let translation = PracticeExplanation.translation(of: question, in: language) {
            // The id hides the translation again for every new question.
            PracticeTranslation(text: translation).id(question.id)
        }
    }
}

/// What the whole sentence means, hidden until the learner asks for it. The meaning takes the
/// place of the button's text, and its space is kept from the start, so the card never moves.
private struct PracticeTranslation: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconWidth: CGFloat = 22
    @State private var isShown = false

    var body: some View {
        Button {
            isShown.toggle()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: isShown ? "eye.slash" : "eye")
                    .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.accent)
                    // The two icons are not equally wide.
                    .frame(width: iconWidth)
                    .animation(nil, value: isShown)
                ZStack(alignment: .leadingFirstTextBaseline) {
                    Text("Show sentence meaning")
                        .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                        .foregroundStyle(Theme.Colors.accent)
                        .opacity(isShown ? 0 : 1)
                        .animation(fade(in: !isShown), value: isShown)
                    Text(verbatim: text)
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.primaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(isShown ? 1 : 0)
                        .animation(fade(in: isShown), value: isShown)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isShown ? Text(verbatim: text) : Text("Show sentence meaning"))
        .accessibilityHint(isShown ? Text("Hide sentence meaning") : Text(verbatim: ""))
    }

    /// Only the text that appears fades. The other one goes at once, so they never overlap.
    private func fade(in appears: Bool) -> Animation? {
        appears && !reduceMotion ? .easeOut(duration: 0.2) : nil
    }
}

/// One of the equal answer buttons under a sentence.
private struct PracticeAnswerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Fonts.sans(18, .medium, relativeTo: .body))
            .foregroundStyle(Theme.Colors.primaryText)
            .frame(maxWidth: .infinity, minHeight: 56)
            .practiceOptionBackground(isSelected: false, fill: Theme.Colors.surface)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

#Preview("Round") {
    let services = AppServices.preview
    PracticeRoundView(session: PracticeSession(
        questions: Array(MockPracticeData.questions.suffix(4)),
        choice: .mixed,
        level: .b1,
        repository: services.practice,
        answers: services.practiceAnswers
    ))
}
