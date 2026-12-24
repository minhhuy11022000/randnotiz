import SwiftUI

/// The end of a round (docs/practice-screens.md, P5 and P5b).
struct PracticeResultView: View {
    @Bindable var session: PracticeSession
    @Environment(\.dismiss) private var dismiss

    private var round: PracticeRound { session.round }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                summary
                if round.missed.isEmpty {
                    if round.countedCount > 0 { leaf }
                } else {
                    missedQuestions
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.screen)
            .padding(.top, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { actions }
        .practiceNotice($session.notice) { await session.loadAnotherRound() }
    }

    // MARK: Sections

    @ViewBuilder
    private var summary: some View {
        PracticeTopicName(choice: round.choice)
            .font(Theme.Fonts.meta)
            .foregroundStyle(Theme.Colors.secondaryText)
        Group {
            if round.countedCount == 0 {
                Text("Round finished")
            } else {
                Text("\(round.correctCount) of \(round.countedCount) correct")
            }
        }
        .font(Theme.Fonts.serif(32, relativeTo: .largeTitle))
        .foregroundStyle(Theme.Colors.primaryText)
        .accessibilityAddTraits(.isHeader)
        Group {
            if !round.missed.isEmpty {
                Text("The ones you missed will come back in your next rounds.")
            } else if round.countedCount > 0 {
                Text("Schön gemacht! Nothing to repeat this time.")
            }
            if round.reportedCount > 0 {
                Text(round.reportedCount == 1
                    ? "1 reported question isn't counted"
                    : "\(round.reportedCount) reported questions aren't counted")
            }
            if session.hasUnsentAnswers {
                Label("Your answers are saved on this device and will sync later.", systemImage: "cloud")
            }
        }
        .font(Theme.Fonts.body)
        .foregroundStyle(Theme.Colors.secondaryText)
    }

    private var leaf: some View {
        Image(systemName: "leaf")
            .font(.system(size: 44, weight: .light))
            .foregroundStyle(Theme.Colors.accent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 72)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var missedQuestions: some View {
        Text("Worth another look")
            .font(Theme.Fonts.sectionTitle)
            .foregroundStyle(Theme.Colors.primaryText)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 20)
        ForEach(round.missed, id: \.question.id) { item in
            SurfaceCard {
                PracticeSentence(item: item, size: 18)
                    // The spoken sentence has only the right words.
                    .accessibilityValue(Text("Your answer: \(item.chosenText ?? ""). Right answer: \(item.question.answerText)."))
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if round.missed.isEmpty {
                Button("Done") { dismiss() }
                    .buttonStyle(.randnotizPrimary)
                Button {
                    Task { await session.loadAnotherRound() }
                } label: {
                    HStack(spacing: 10) {
                        if session.isLoadingRound { ProgressView() }
                        Text("Another round")
                    }
                }
                .buttonStyle(.randnotizSecondary)
                .allowsHitTesting(!session.isLoadingRound)
            } else {
                Button("Practise missed questions") { session.practiseMissed() }
                    .buttonStyle(.randnotizPrimary)
                Button("Done") { dismiss() }
                    .buttonStyle(.randnotizSecondary)
            }
        }
        .padding(.horizontal, Theme.Spacing.screen)
        .padding(.vertical, 12)
        .background(Theme.Colors.background)
    }
}
