import SwiftUI

/// What the AI says about each sentence of a round.
struct SentenceResultView: View {
    let round: SentenceRound
    let feedback: [SentenceFeedback]
    @Environment(\.dismiss) private var dismiss

    private var goodCount: Int { feedback.count(where: \.isAllGood) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(goodCount) of \(feedback.count) sentences are good as they are")
                    .font(Theme.Fonts.serif(28, relativeTo: .title))
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                if feedback.contains(where: \.needsWork) {
                    Text("Words with a mistake come back in a later round.")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                ForEach(feedback.indices, id: \.self) { index in
                    SentenceFeedbackCard(
                        word: round.words[index].text,
                        sentence: round.texts[index].trimmingCharacters(in: .whitespacesAndNewlines),
                        feedback: feedback[index]
                    )
                }
                Text("AI can be wrong, especially about what sounds natural.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.screen)
            .padding(.top, 28)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Done") { dismiss() }
                .buttonStyle(.randnotizPrimary)
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 12)
                .background(Theme.Colors.background)
        }
    }
}

private struct SentenceFeedbackCard: View {
    let word: String
    let sentence: String
    let feedback: SentenceFeedback

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(german: word)
                    .font(Theme.Fonts.sans(14, .semibold, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.secondaryText)
                Text(german: sentence)
                    .font(Theme.Fonts.diary)
                    .foregroundStyle(Theme.Colors.primaryText)
                if !feedback.spellingOK {
                    labelled("Corrected") { Text(corrected).font(Theme.Fonts.diary) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    mark("Spelling and grammar", isOK: feedback.spellingOK)
                    mark("Meaning", isOK: feedback.meaningOK)
                    mark("Sounds natural", isOK: feedback.naturalOK)
                }
                if !feedback.explanation.isEmpty {
                    Text(verbatim: feedback.explanation)
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                if let natural = feedback.naturalVersion {
                    labelled("More natural") { Text(german: natural).font(Theme.Fonts.diary) }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func labelled(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.Fonts.caption)
                .foregroundStyle(Theme.Colors.secondaryText)
            content()
                .foregroundStyle(Theme.Colors.primaryText)
        }
    }

    private func mark(_ title: LocalizedStringKey, isOK: Bool) -> some View {
        Label {
            Text(title)
                .foregroundStyle(Theme.Colors.primaryText)
        } icon: {
            Image(systemName: isOK ? "checkmark.circle" : "pencil")
                .foregroundStyle(isOK ? Theme.Colors.accent : Theme.Colors.secondaryText)
        }
        .font(Theme.Fonts.meta)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isOK ? Text("Good") : Text("Needs work"))
    }

    /// Changed words in soft yellow, as in the journal.
    private var corrected: AttributedString {
        var result = AttributedString()
        for part in SentenceDiff.parts(of: feedback.corrected, comparedTo: sentence) {
            if !result.characters.isEmpty { result += AttributedString(" ") }
            var word = AttributedString(part.text)
            if part.isNew {
                word.backgroundColor = Theme.Colors.highlight
                word.foregroundColor = Theme.Colors.onHighlight
            }
            result += word
        }
        result.languageIdentifier = "de"
        return result
    }
}

#Preview {
    let words = [
        SentenceWord(id: "1", text: "jdm Bescheid geben", meaning: ""),
        SentenceWord(id: "2", text: "der Vorschlag", meaning: ""),
    ]
    SentenceResultView(
        round: SentenceRound(words: words, level: .b1, service: MockSentenceChecker()),
        feedback: [
            SentenceFeedback(
                corrected: "Ich gebe dir morgen Bescheid.", spellingOK: false, meaningOK: true, naturalOK: true,
                naturalVersion: nil, explanation: "„Bescheid geben“ takes the dative: „dir“, not „dich“."
            ),
            SentenceFeedback(
                corrected: "Ich tue einen Vorschlag.", spellingOK: true, meaningOK: true, naturalOK: false,
                naturalVersion: "Ich mache einen Vorschlag.", explanation: "Germans say „einen Vorschlag machen“."
            ),
        ]
    )
}
