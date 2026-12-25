import Foundation

/// The explanation under a finished question (spec section 3.5). Built from the question's
/// stored facts, never by AI, so it always agrees with the answer.
enum PracticeExplanation {
    /// A German phrase and what it means: "aus etwas stammen", "to come from something".
    struct Meaning: Hashable, Sendable {
        let phrase: String
        let meaning: String
    }

    /// What the whole phrase means, after right and wrong answers alike. A case question
    /// without a stored phrase falls back to its preposition.
    static func meaning(
        of question: PracticeQuestion,
        in language: AppLanguage,
        syllabus: PracticeSyllabus = .shared
    ) -> Meaning? {
        if let phrase = question.verbPhrase {
            return syllabus.meaning(ofPhrase: phrase, in: language).map { Meaning(phrase: phrase, meaning: $0) }
        }
        let stored = switch language {
        case .english: question.phraseEnglish
        case .german: question.phraseGerman
        case .vietnamese: question.phraseVietnamese
        }
        if let phrase = question.phrase, let stored {
            return Meaning(phrase: phrase, meaning: stored)
        }
        return syllabus.gloss(of: question.preposition, in: language)
            .map { Meaning(phrase: question.preposition, meaning: $0) }
    }

    /// The whole sentence in the interface language, shown only on request. `nil` in German,
    /// because the sentence is German already.
    static func translation(of question: PracticeQuestion, in language: AppLanguage) -> String? {
        switch language {
        case .english: question.sentenceEnglish
        case .german: nil
        case .vietnamese: question.sentenceVietnamese
        }
    }

    /// The rule behind the answer in one or two short lines, in the interface language.
    static func lines(for question: PracticeQuestion, in language: AppLanguage) -> [String] {
        var lines = [rule(for: question, in: language) + " " + change(of: question, in: language)]
        if let contraction = question.contraction {
            lines.append("\(question.preposition) + \(question.determiner) = \(contraction)")
        }
        return lines
    }

    private static func rule(for question: PracticeQuestion, in language: AppLanguage) -> String {
        let preposition = question.preposition
        let caseName = name(of: question.grammaticalCase, in: language)

        if let phrase = question.verbPhrase {
            // "sich freuen auf" is the verb "sich freuen" and its preposition. The same goes
            // for a noun: "Mitleid mit".
            let verb = phrase.split(separator: " ").dropLast().joined(separator: " ")
            return switch language {
            case .english: "“\(verb)” goes with “\(preposition)” + \(caseName)."
            case .german: "„\(verb)“ steht mit „\(preposition)“ + \(caseName)."
            case .vietnamese: "“\(verb)” đi với “\(preposition)” + \(caseName)."
            }
        }
        return switch (question.twoWayUse, language) {
        case (.direction, .english): "Wohin? Movement towards a place takes the accusative."
        case (.direction, .german): "Wohin? Bei einer Richtung steht der Akkusativ."
        case (.direction, .vietnamese): "Wohin? Chỉ hướng di chuyển đến đâu thì dùng Akkusativ."
        case (.place, .english): "Wo? A fixed place takes the dative."
        case (.place, .german): "Wo? Bei einem Ort steht der Dativ."
        case (.place, .vietnamese): "Wo? Chỉ vị trí cố định thì dùng Dativ."
        case (.time, .english): "Wann? With a time, “\(preposition)” takes the dative."
        case (.time, .german): "Wann? Bei der Zeit steht „\(preposition)“ mit Dativ."
        case (.time, .vietnamese): "Wann? Khi chỉ thời gian, “\(preposition)” đi với Dativ."
        case (nil, .english): "“\(preposition)” takes the \(caseName)."
        case (nil, .german): "„\(preposition)“ steht mit \(caseName)."
        case (nil, .vietnamese): "“\(preposition)” đi với \(caseName)."
        }
    }

    /// "der Bus → den Bus", or "die Wand (accusative)" when nothing changes.
    private static func change(of question: PracticeQuestion, in language: AppLanguage) -> String {
        let base = nominative(of: question)
        let answer = "\(question.determiner) \(question.noun)"
        return base == answer ? "\(answer) (\(name(of: question.grammaticalCase, in: language)))" : "\(base) → \(answer)"
    }

    /// The noun in the nominative with the sentence's own article: "der Bus", "mein Chef".
    private static func nominative(of question: PracticeQuestion) -> String {
        guard question.article != "der" else { return question.nounBase }
        let noun = question.nounBase.split(separator: " ").dropFirst().joined(separator: " ")
        let ending = question.plural || question.gender == .feminine ? "e" : ""
        return "\(question.article)\(ending) \(noun)"
    }

    /// Vietnamese courses use the German names of the cases.
    private static func name(of grammaticalCase: PracticeQuestion.GrammaticalCase, in language: AppLanguage) -> String {
        switch (grammaticalCase, language) {
        case (.accusative, .english): "accusative"
        case (.dative, .english): "dative"
        case (.genitive, .english): "genitive"
        case (.accusative, .german), (.accusative, .vietnamese): "Akkusativ"
        case (.dative, .german), (.dative, .vietnamese): "Dativ"
        case (.genitive, .german), (.genitive, .vietnamese): "Genitiv"
        }
    }
}
