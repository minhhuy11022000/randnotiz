import Foundation

/// Stands in for `check-sentences` on mock data. Knows only two mistakes: a sentence that starts
/// with a small letter, and one without a mark at the end.
actor MockSentenceChecker: SentenceCheckService {
    private let latency: Duration
    private var left: Int
    private let isOffline: Bool

    init(latency: Duration = .milliseconds(900), checksLeft: Int = 3, isOffline: Bool = false) {
        self.latency = latency
        left = checksLeft
        self.isOffline = isOffline
    }

    func checksLeft() async -> Int? { isOffline ? nil : left }

    func check(_ sentences: [WrittenSentence], level: PracticeLevel) async -> SentenceCheckOutcome {
        try? await Task.sleep(for: latency * 2)
        if isOffline { return .unavailable }
        guard left > 0 else { return .limitReached }
        left -= 1
        return .checked(sentences.map { sentence in
            var corrected = sentence.text.prefix(1).uppercased() + sentence.text.dropFirst()
            if let last = corrected.last, !".!?".contains(last) { corrected += "." }
            let isRight = corrected == sentence.text
            return SentenceFeedback(
                corrected: corrected,
                spellingOK: isRight,
                meaningOK: true,
                naturalOK: true,
                naturalVersion: nil,
                explanation: isRight ? "" : "A sentence starts with a capital letter and ends with a full stop."
            )
        })
    }
}
