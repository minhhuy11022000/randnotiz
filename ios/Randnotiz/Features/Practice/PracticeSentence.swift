import SwiftUI

/// The German sentence with its two gaps, in every state of a question
/// (docs/practice-screens.md, P3 to P3d).
struct PracticeSentence: View {
    let item: PracticeRound.Item
    var size: CGFloat = 24

    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()
    @ScaledMetric(relativeTo: .title2) private var scale: CGFloat = 1

    private enum Piece {
        case word(String)
        case gap(isActive: Bool)
        /// The learner's first choice while the second step is open. Neutral, so it does
        /// not say yet whether it is right.
        case chosen(String)
        /// The right answer, or the one word of it that the learner got right.
        case right(String)
        /// A wrong choice, struck through. The right words follow as `correction`.
        case wrong(String)
        case correction(String)
    }

    var body: some View {
        PracticeFlowLayout(spacing: size * 0.24 * scale, lineSpacing: size * 0.4 * scale) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                view(for: piece)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spokenSentence))
    }

    private var pieces: [Piece] {
        let question = item.question
        let gaps: [Piece] = switch item.step {
        case .preposition:
            [.gap(isActive: true), .gap(isActive: false)]
        case .determiner:
            [.chosen(item.chosenPreposition ?? ""), .gap(isActive: true)]
        case .finished:
            answer
        }
        return words(question.textBeforeGaps) + gaps + words(question.textAfterGaps)
    }

    private var answer: [Piece] {
        guard let mistake = item.mistake else { return [.right(item.question.answerText)] }
        return [
            mistake.before.map { .right($0) },
            .wrong(mistake.wrong),
            .correction(mistake.right),
            mistake.after.map { .right($0) },
        ].compactMap { $0 }
    }

    private func words(_ text: String) -> [Piece] {
        text.split(separator: " ").map { .word(String($0)) }
    }

    @ViewBuilder
    private func view(for piece: Piece) -> some View {
        switch piece {
        case .word(let word):
            text(word)
                .foregroundStyle(Theme.Colors.primaryText)
        case .gap(let isActive):
            // Hidden text gives the gap its width, height and baseline in every text size.
            text("unter")
                .hidden()
                .background(isActive ? Theme.Colors.accent.opacity(0.1) : .clear)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(isActive ? Theme.Colors.accent : Theme.Colors.secondaryText.opacity(0.6))
                        .frame(height: isActive ? 2 : 1)
                }
        case .chosen(let word):
            text(word, weight: .semibold)
                .foregroundStyle(Theme.Colors.primaryText)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Theme.Colors.secondaryText.opacity(0.6))
                        .frame(height: 1)
                }
        case .right(let answer):
            text(answer, weight: .semibold)
                .foregroundStyle(Theme.Colors.accent)
        case .wrong(let answer):
            text(answer)
                .strikethrough()
                .foregroundStyle(Theme.Colors.mistake)
        case .correction(let answer):
            text(answer, weight: .semibold)
                .underline()
                .foregroundStyle(Theme.Colors.onHighlight)
                .padding(.horizontal, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.Colors.highlight)
                )
        }
    }

    private func text(_ string: String, weight: Theme.Fonts.Weight = .regular) -> Text {
        Text(verbatim: string)
            .font(Theme.Fonts.sans(size, weight, relativeTo: .title2))
    }

    /// Reads an open gap as "blank" and the rest with a German voice. A finished
    /// sentence is read with the right answer only.
    private var spokenSentence: AttributedString {
        let question = item.question
        func german(_ text: String) -> AttributedString {
            var result = AttributedString(text)
            result.languageIdentifier = "de"
            return result
        }
        let blank = AttributedString(", " + language.localized("blank"))
        let gaps = switch item.step {
        case .preposition: blank + blank + AttributedString(", ")
        case .determiner: german(" " + (item.chosenPreposition ?? "")) + blank + AttributedString(", ")
        case .finished: german(" " + question.answerText + " ")
        }
        return german(question.textBeforeGaps.trimmingCharacters(in: .whitespaces))
            + gaps
            + german(question.textAfterGaps.trimmingCharacters(in: .whitespaces))
    }
}

/// "für den → auf den": the learner's answer with its wrong part struck through, then the right one.
struct PracticeAnswerChange: View {
    let item: PracticeRound.Item

    var body: some View {
        if let chosen = item.chosenText, let mistake = item.mistake {
            let answer = item.question.answerText
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if let before = mistake.before { Text(verbatim: before) }
                    Text(verbatim: mistake.wrong)
                        .strikethrough()
                        .foregroundStyle(Theme.Colors.mistake)
                    if let after = mistake.after { Text(verbatim: after) }
                }
                .foregroundStyle(Theme.Colors.secondaryText)
                Image(systemName: "arrow.right")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.secondaryText)
                Text(verbatim: answer)
                    .font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                    .foregroundStyle(Theme.Colors.primaryText)
            }
            .font(Theme.Fonts.body)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Your answer: \(chosen). Right answer: \(answer)."))
        }
    }
}

/// Places words one after another and wraps like text, with a shared baseline on each line.
struct PracticeFlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    private struct Line {
        var items: [(index: Int, x: CGFloat, size: CGSize, baseline: CGFloat)] = []
        var width: CGFloat = 0
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(maxWidth: proposal.width ?? .infinity, subviews: subviews)
        let height = lines.reduce(0) { $0 + $1.ascent + $1.descent }
        return CGSize(
            width: lines.map(\.width).max() ?? 0,
            height: height + lineSpacing * CGFloat(max(lines.count - 1, 0))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(maxWidth: bounds.width, subviews: subviews) {
            for item in line.items {
                subviews[item.index].place(
                    at: CGPoint(x: bounds.minX + item.x, y: y + line.ascent - item.baseline),
                    proposal: ProposedViewSize(item.size)
                )
            }
            y += line.ascent + line.descent + lineSpacing
        }
    }

    private func lines(maxWidth: CGFloat, subviews: Subviews) -> [Line] {
        var lines: [Line] = []
        var line = Line()
        for index in subviews.indices {
            let subview = subviews[index]
            var size = subview.sizeThatFits(.unspecified)
            if size.width > maxWidth {
                // One very long word in a very large text size: let it break.
                size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            let baseline = subview.dimensions(in: ProposedViewSize(size))[VerticalAlignment.firstTextBaseline]
            // Half a point of tolerance: the size that was measured can come back rounded.
            if !line.items.isEmpty, line.width + spacing + size.width > maxWidth + 0.5 {
                lines.append(line)
                line = Line()
            }
            let x = line.items.isEmpty ? 0 : line.width + spacing
            line.items.append((index, x, size, baseline))
            line.width = x + size.width
            line.ascent = max(line.ascent, baseline)
            line.descent = max(line.descent, size.height - baseline)
        }
        if !line.items.isEmpty { lines.append(line) }
        return lines
    }
}
