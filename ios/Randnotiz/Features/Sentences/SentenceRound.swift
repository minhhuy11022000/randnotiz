import Foundation
import Observation

/// One round: write a sentence with each word, then have all of them checked at once.
@MainActor
@Observable
final class SentenceRound: Identifiable {
    enum Phase: Equatable {
        case writing
        case checking
        /// One element per word.
        case checked([SentenceFeedback])
    }

    enum Problem: Equatable {
        case unavailable
        case limitReached
    }

    /// Longer sentences are cut while typing.
    static let maxLength = 300

    let id = UUID()
    private(set) var words: [SentenceWord]
    private(set) var texts: [String]
    private(set) var index = 0
    private(set) var phase: Phase = .writing
    var problem: Problem?

    private let level: PracticeLevel
    private let service: any SentenceCheckService
    /// Another word for the learner, or `nil` when the chosen decks have no more.
    private let replacement: @MainActor ([SentenceWord]) -> SentenceWord?
    private let onChecked: @MainActor ([(word: SentenceWord, feedback: SentenceFeedback)]) -> Void
    /// Words that were swapped away don't come back in this round.
    private var skipped: [SentenceWord] = []

    init(
        words: [SentenceWord],
        level: PracticeLevel,
        service: any SentenceCheckService,
        replacement: @escaping @MainActor ([SentenceWord]) -> SentenceWord? = { _ in nil },
        onChecked: @escaping @MainActor ([(word: SentenceWord, feedback: SentenceFeedback)]) -> Void = { _ in }
    ) {
        self.words = words
        texts = words.map { _ in "" }
        self.level = level
        self.service = service
        self.replacement = replacement
        self.onChecked = onChecked
    }

    var word: SentenceWord { words[index] }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index == words.count - 1 }
    var canGoOn: Bool { !Self.isBlank(texts[index]) }
    /// Closing now would lose something the learner wrote.
    var hasUncheckedText: Bool {
        if case .checked = phase { return false }
        return texts.contains { !Self.isBlank($0) }
    }

    var text: String {
        get { texts[index] }
        set { texts[index] = String(newValue.prefix(Self.maxLength)) }
    }

    func back() {
        guard phase == .writing, !isFirst else { return }
        index -= 1
    }

    /// The next word, or the check after the last one.
    func goOn() async {
        guard phase == .writing, canGoOn else { return }
        if isLast { await check() } else { index += 1 }
    }

    func swapWord() {
        guard phase == .writing, let new = replacement(words + skipped) else { return }
        skipped.append(word)
        words[index] = new
        texts[index] = ""
    }

    func check() async {
        guard phase == .writing, !texts.contains(where: Self.isBlank) else { return }
        phase = .checking
        problem = nil
        let sentences = zip(words, texts).map {
            WrittenSentence(word: $0, text: $1.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        switch await service.check(sentences, level: level) {
        case .checked(let feedback) where feedback.count == words.count:
            phase = .checked(feedback)
            onChecked(zip(words, feedback).map { (word: $0, feedback: $1) })
        case .checked, .unavailable:
            phase = .writing
            problem = .unavailable
        case .limitReached:
            phase = .writing
            problem = .limitReached
        }
    }

    private static func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }
}
