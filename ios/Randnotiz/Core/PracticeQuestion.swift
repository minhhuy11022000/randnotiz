import Foundation

/// The learner's German level (spec section 3.2). A level includes everything below it.
enum PracticeLevel: String, Codable, CaseIterable, Comparable, Identifiable, Sendable {
    case a1 = "A1"
    case a2 = "A2"
    case b1 = "B1"
    case b2 = "B2"

    var id: String { rawValue }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// A practice topic. The raw values are the ids used by the server and in `syllabus-v1.json`.
enum PracticeTopic: String, Codable, CaseIterable, Identifiable, Sendable {
    case caseDative = "case_dative"
    case caseAccusative = "case_accusative"
    case caseTwoWay = "case_two_way"
    case caseGenitive = "case_genitive"
    case verbAccusative = "verb_accusative"
    case verbDative = "verb_dative"
    case nounPreposition = "noun_preposition"

    var id: String { rawValue }
}

/// What a round is about: one topic, one missed pair, or a bit of everything.
enum PracticeChoice: Hashable, Sendable {
    case mixed
    case topic(PracticeTopic)
    /// Started from Trends.
    case pair(PracticePair)

    /// The `p_topic` argument of `get_practice_round`.
    var serverID: String {
        switch self {
        case .mixed: "mixed"
        case .topic(let topic): topic.rawValue
        case .pair(let pair): pair.topic.rawValue
        }
    }
}

/// One question from the bank. Mirrors `public.practice_questions` (migration 0006).
struct PracticeQuestion: Identifiable, Codable, Hashable, Sendable {
    enum GrammaticalCase: String, Codable, Sendable {
        case accusative, dative, genitive
    }

    enum Gender: String, Codable, Sendable {
        case masculine = "m"
        case feminine = "f"
        case neuter = "n"
    }

    /// Why a two-way preposition takes its case.
    enum TwoWayUse: String, Codable, Sendable {
        case direction, place, time
    }

    let id: UUID
    let topic: PracticeTopic
    let level: PracticeLevel
    /// Has `{prep} {det} ` once, followed by the noun.
    let sentence: String
    let preposition: String
    let prepositionOptions: [String]
    /// The article in the right case.
    let determiner: String
    let determinerOptions: [String]
    /// The article's dictionary form: "der", "ein", "mein" …
    let article: String
    /// Nominative with the definite article: "der Bus", "die Kinder".
    let nounBase: String
    let gender: Gender
    let plural: Bool
    let grammaticalCase: GrammaticalCase
    let twoWayUse: TwoWayUse?
    /// For example "warten auf", or "Mitleid mit" in the noun topic. `nil` in case topics.
    let verbPhrase: String?
    /// The words around the preposition in dictionary form, "in der Küche sein", and what they
    /// mean. Only in case topics, and `nil` before migration 0012 (Vietnamese: 0013).
    var phrase: String? = nil
    var phraseEnglish: String? = nil
    var phraseGerman: String? = nil
    var phraseVietnamese: String? = nil
    /// The finished sentence in other languages. `nil` before migration 0016.
    var sentenceEnglish: String? = nil
    var sentenceVietnamese: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, topic, level, sentence, preposition, determiner, article, gender, plural
        case prepositionOptions = "preposition_options"
        case determinerOptions = "determiner_options"
        case nounBase = "noun_base"
        case grammaticalCase = "grammatical_case"
        case twoWayUse = "two_way_use"
        case verbPhrase = "verb_phrase"
        case phrase
        case phraseEnglish = "phrase_en"
        case phraseGerman = "phrase_de"
        case phraseVietnamese = "phrase_vi"
        case sentenceEnglish = "sentence_en"
        case sentenceVietnamese = "sentence_vi"
    }

    private static let gaps = "{prep} {det}"

    /// The sentence up to the gaps, with its trailing space.
    var textBeforeGaps: String {
        sentence.range(of: Self.gaps).map { String(sentence[..<$0.lowerBound]) } ?? sentence
    }

    /// The sentence from the space before the noun.
    var textAfterGaps: String {
        sentence.range(of: Self.gaps).map { String(sentence[$0.upperBound...]) } ?? ""
    }

    /// The noun as it stands in the sentence, for example "Kindern".
    var noun: String {
        String(textAfterGaps.dropFirst().prefix { $0.isLetter || $0 == "-" })
    }

    /// "am" for "an dem", or `nil` when the two words stay apart.
    var contraction: String? { Self.contractions["\(preposition) \(determiner)"] }

    /// Any preposition and article as they would stand in a sentence: "auf den", "am".
    static func joined(_ preposition: String, _ determiner: String) -> String {
        let text = "\(preposition) \(determiner)"
        return contractions[text] ?? text
    }

    /// What stands in the finished sentence: "auf den", or "am".
    var answerText: String { Self.joined(preposition, determiner) }

    var finishedSentence: String { textBeforeGaps + answerText + textAfterGaps }

    private static let contractions = [
        "an dem": "am", "an das": "ans", "bei dem": "beim", "in dem": "im", "in das": "ins",
        "von dem": "vom", "zu dem": "zum", "zu der": "zur",
    ]
}

/// One answered question. Mirrors `public.practice_answers`.
struct PracticeAnswer: Identifiable, Codable, Hashable, Sendable {
    /// Made on the device, so sending an answer twice does no harm.
    let id: UUID
    let questionID: UUID
    let roundID: UUID
    let chosenPreposition: String
    let chosenDeterminer: String
    let prepositionCorrect: Bool
    let determinerCorrect: Bool
    let isRetry: Bool
    let answeredAt: Date
}

/// A question the learner thinks is faulty. Mirrors `public.practice_question_reports`.
struct PracticeReport: Hashable, Sendable {
    enum Reason: String, CaseIterable, Identifiable, Sendable {
        case wrongAnswer = "wrong_answer"
        case severalAnswers = "several_answers"
        case unnatural
        case other

        var id: String { rawValue }
    }

    static let commentLimit = 500

    let questionID: UUID
    var reason: Reason
    var comment: String

    var trimmedComment: String { comment.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// "Something else" needs a comment. The database checks the same rules.
    var canBeSent: Bool {
        // Postgres counts code points, not characters.
        trimmedComment.unicodeScalars.count <= Self.commentLimit && (reason != .other || !trimmedComment.isEmpty)
    }
}

/// How the learner is doing in one topic. A row of `get_practice_overview()`.
struct PracticeTopicStats: Hashable, Sendable {
    let topic: PracticeTopic
    /// Journal entries of the last 30 days with a mistake from this topic.
    var journalEntries = 0
    var lastJournalMistake: Date?
    /// Of the last 20 answers.
    var answered = 0
    var correct = 0

    /// Below this many answers a topic shows "New" instead of a score.
    static let minimumForScore = 5
    var showsScore: Bool { answered >= Self.minimumForScore }
}
