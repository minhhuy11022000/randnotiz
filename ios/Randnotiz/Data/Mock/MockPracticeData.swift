import Foundation

/// Two questions per topic for the mock backend, copied from the starting bank
/// (`backend/practice/questions-v1.txt`) and, for nouns, from `questions-v3.txt`.
enum MockPracticeData {
    static let questions: [PracticeQuestion] = [
        PracticeQuestion(
            id: id(1), topic: .caseDative, level: .a1,
            sentence: "Ich fahre {prep} {det} Bus zur Arbeit.",
            preposition: "mit", prepositionOptions: ["aus", "für", "mit", "seit"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Bus", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(2), topic: .caseDative, level: .a1,
            sentence: "Er arbeitet {prep} {det} Bank.",
            preposition: "bei", prepositionOptions: ["aus", "bei", "seit", "um"],
            determiner: "einer", determinerOptions: ["eine", "einen", "einer"],
            article: "ein", nounBase: "die Bank", gender: .feminine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(3), topic: .caseAccusative, level: .a1,
            sentence: "Das Geschenk ist {prep} {det} Lehrerin.",
            preposition: "für", prepositionOptions: ["aus", "durch", "für", "um"],
            determiner: "die", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Lehrerin", gender: .feminine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(4), topic: .caseAccusative, level: .a1,
            sentence: "Wir laufen jeden Morgen {prep} {det} Park.",
            preposition: "durch", prepositionOptions: ["durch", "für", "ohne", "seit"],
            determiner: "den", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Park", gender: .masculine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(5), topic: .caseTwoWay, level: .a1,
            sentence: "Das Bild hängt {prep} {det} Wand.",
            preposition: "an", prepositionOptions: ["an", "aus", "durch", "in"],
            determiner: "der", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Wand", gender: .feminine, plural: false,
            grammaticalCase: .dative, twoWayUse: .place, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(6), topic: .caseTwoWay, level: .a2,
            sentence: "Ich hänge das Bild {prep} {det} Wand.",
            preposition: "an", prepositionOptions: ["an", "in", "mit", "zwischen"],
            determiner: "die", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Wand", gender: .feminine, plural: false,
            grammaticalCase: .accusative, twoWayUse: .direction, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(7), topic: .caseGenitive, level: .b1,
            sentence: "Ich kann heute {prep} {det} Grippe nicht arbeiten.",
            preposition: "wegen", prepositionOptions: ["innerhalb", "statt", "trotz", "wegen"],
            determiner: "der", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Grippe", gender: .feminine, plural: false,
            grammaticalCase: .genitive, twoWayUse: nil, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(8), topic: .caseGenitive, level: .b1,
            sentence: "Wir sind {prep} {det} Regens spazieren gegangen.",
            preposition: "trotz", prepositionOptions: ["außerhalb", "innerhalb", "statt", "trotz"],
            determiner: "des", determinerOptions: ["den", "der", "des"],
            article: "der", nounBase: "der Regen", gender: .masculine, plural: false,
            grammaticalCase: .genitive, twoWayUse: nil, verbPhrase: nil
        ),
        PracticeQuestion(
            id: id(9), topic: .verbAccusative, level: .a2,
            sentence: "Ich warte schon lange {prep} {det} Bus.",
            preposition: "auf", prepositionOptions: ["auf", "für", "um", "über"],
            determiner: "den", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Bus", gender: .masculine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: "warten auf"
        ),
        PracticeQuestion(
            id: id(10), topic: .verbAccusative, level: .a2,
            sentence: "Ich denke oft {prep} {det} Großeltern.",
            preposition: "an", prepositionOptions: ["an", "auf", "für", "um"],
            determiner: "meine", determinerOptions: ["meine", "meinem", "meinen"],
            article: "mein", nounBase: "die Großeltern", gender: .neuter, plural: true,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: "denken an"
        ),
        PracticeQuestion(
            id: id(11), topic: .verbDative, level: .b1,
            sentence: "Viele Schüler nehmen {prep} {det} Ausflug teil.",
            preposition: "an", prepositionOptions: ["an", "auf", "für", "über"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Ausflug", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: "teilnehmen an"
        ),
        PracticeQuestion(
            id: id(12), topic: .verbDative, level: .a2,
            sentence: "Eine Touristin hat mich {prep} {det} Weg gefragt.",
            preposition: "nach", prepositionOptions: ["an", "mit", "nach", "von"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Weg", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: "fragen nach"
        ),
        PracticeQuestion(
            id: id(13), topic: .nounPreposition, level: .b1,
            sentence: "Ich habe Mitleid {prep} {det} Hund.",
            preposition: "mit", prepositionOptions: ["an", "mit", "zu", "über"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Hund", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: "Mitleid mit"
        ),
        PracticeQuestion(
            id: id(14), topic: .nounPreposition, level: .b1,
            sentence: "Er übernimmt die Verantwortung {prep} {det} Fehler.",
            preposition: "für", prepositionOptions: ["an", "auf", "für", "um"],
            determiner: "den", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Fehler", gender: .masculine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: "Verantwortung für"
        ),
    ]

    /// The journal rules that point to a topic, as in `syllabus-v1.json`.
    static let journalRules: [PracticeTopic: Set<String>] = [
        .caseDative: ["kasus.dativ.mit", "kasus.dativ.praeposition"],
        .caseAccusative: ["kasus.akkusativ.praeposition"],
        .caseTwoWay: ["kasus.wechselpraeposition"],
        .caseGenitive: ["kasus.genitiv"],
        .verbAccusative: ["verbprep.praeposition", "verbprep.kasus"],
        .verbDative: ["verbprep.praeposition", "verbprep.kasus"],
        .nounPreposition: [],
    ]

    /// Eight weeks of answers that slowly get better, for previews. Dative goes well here,
    /// while the mock journal still has dative mistakes.
    static func seededAnswers(now: Date) -> [PracticeAnswer] {
        (0..<8).flatMap { week in
            questions.enumerated().map { index, question in
                let isWrong = question.topic != .caseDative && (index * 5 + week * 3) % 10 < 2 + week / 2
                return PracticeAnswer(
                    id: UUID(),
                    questionID: question.id,
                    roundID: UUID(),
                    chosenPreposition: question.preposition,
                    chosenDeterminer: isWrong ? "" : question.determiner,
                    prepositionCorrect: true,
                    determinerCorrect: !isWrong,
                    isRetry: false,
                    answeredAt: now.addingTimeInterval(-Double(week * 7 + 1) * 86_400 + Double(index) * 60)
                )
            }
        }
    }

    private static func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "c0000000-0000-4000-8000-%012d", number))!
    }
}
