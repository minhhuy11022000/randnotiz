import Foundation

/// A word the learner got wrong lately, as the practice reminder asks for it.
struct MissedWord: Codable, Equatable, Sendable {
    /// What stands before the gap: "warten" in "warten auf". `nil` in case topics.
    let phraseStart: String?
    let preposition: String

    init(_ pair: PracticePair) {
        let ending = " " + pair.preposition
        phraseStart = pair.verbPhrase.flatMap { $0.hasSuffix(ending) ? String($0.dropLast(ending.count)) : nil }
        preposition = pair.preposition
    }

    /// Asks without giving the answer away: "warten + ?" or "mit + welcher Fall?".
    var question: String { phraseStart.map { "\($0) + ?" } ?? "\(preposition) + welcher Fall?" }
}

/// What the practice reminder says on a day. Two of three days ask for a missed word,
/// the others and those without missed words take a general line.
struct PracticeReminderText: Equatable, Sendable {
    /// German in every interface language.
    let title: String
    /// The English text, which is also the key in `Localizable.xcstrings`.
    let body: String

    /// More than this is a long list to get through and hides the worst ones.
    static let maxWords = 7

    static func of(_ date: Date, missed: [MissedWord], calendar: Calendar) -> PracticeReminderText {
        let day = calendar.dayNumber(of: date)
        guard !missed.isEmpty else { return general[day % general.count] }
        let round = day / 3
        if day % 3 == 2 { return general[round % general.count] }
        let turn = round * 2 + day % 3
        let word = missed[turn % missed.count]
        let bodies = word.phraseStart == nil ? caseBodies : phraseBodies
        return PracticeReminderText(title: word.question, body: bodies[turn % bodies.count])
    }

    static let phraseBodies = [
        "Which preposition was it? You missed this one lately.",
        "Still remember it? A short round brings it back.",
    ]

    static let caseBodies = [
        "Dative, accusative or genitive? You missed this one lately.",
        "Do you know the case now? Check it in a short round.",
    ]

    static let general: [PracticeReminderText] = [
        .init(title: "Zeit für eine kleine Runde?", body: "Ten questions, a few minutes. Ready when you are."),
        .init(title: "Auf, an oder über?", body: "Prepositions are easier with a little practice every day."),
        .init(title: "Der, den oder dem?", body: "Find out in a short round."),
        .init(title: "Hast du heute schon geübt?", body: "Not yet? One round is enough for today."),
        .init(title: "Na, noch fit in Präpositionen?", body: "Prove it in ten questions."),
        .init(title: "Übung macht den Meister!", body: "Practice makes perfect. Start with one round."),
        .init(title: "Die Präpositionen warten auf dich.", body: "They are waiting for you. With “auf” and accusative, of course."),
    ]
}
