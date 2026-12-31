import Foundation

/// A sentence the learner wrote with a word.
struct WrittenSentence: Hashable, Sendable {
    let word: SentenceWord
    let text: String
}

/// What the AI says about one sentence.
struct SentenceFeedback: Codable, Hashable, Sendable {
    /// The sentence with its spelling and grammar mistakes fixed.
    let corrected: String
    /// Spelling, grammar and punctuation.
    let spellingOK: Bool
    /// The word is used with its meaning, and the sentence makes sense.
    let meaningOK: Bool
    let naturalOK: Bool
    /// A sentence that sounds more natural, or `nil` when there is nothing to improve.
    let naturalVersion: String?
    /// In the interface language. Can be empty.
    let explanation: String

    enum CodingKeys: String, CodingKey {
        case corrected
        case spellingOK = "spelling_ok"
        case meaningOK = "meaning_ok"
        case naturalOK = "natural_ok"
        case naturalVersion = "natural_version"
        case explanation
    }

    var isAllGood: Bool { spellingOK && meaningOK && naturalOK }
    /// The word comes back in a later round. A sentence that is only a little unnatural is good enough.
    var needsWork: Bool { !spellingOK || !meaningOK }
}

enum SentenceCheckOutcome: Hashable, Sendable {
    /// One element per sentence, in the same order.
    case checked([SentenceFeedback])
    case unavailable
    /// The day's checks were made.
    case limitReached
}

/// Checks a round of sentences with AI. The server limits how often per day.
protocol SentenceCheckService: Sendable {
    func check(_ sentences: [WrittenSentence], level: PracticeLevel) async -> SentenceCheckOutcome
    /// Checks left today, or `nil` when the server can't be reached.
    func checksLeft() async -> Int?
}

/// Marks what changed between the learner's sentence and the corrected one.
enum SentenceDiff {
    struct Part: Equatable, Sendable {
        let text: String
        let isNew: Bool
    }

    /// The corrected sentence word by word. `isNew` for the words the learner didn't write like this.
    static func parts(of corrected: String, comparedTo original: String) -> [Part] {
        func words(_ text: String) -> [String] { text.split(whereSeparator: \.isWhitespace).map(String.init) }
        let new = words(corrected)
        let inserted = Set(new.difference(from: words(original)).insertions.map { change in
            switch change {
            case .insert(let offset, _, _), .remove(let offset, _, _): offset
            }
        })
        return new.enumerated().map { Part(text: $1, isNew: inserted.contains($0)) }
    }
}
