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
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: nil,
            phrase: "mit dem Bus fahren", phraseEnglish: "to go by bus",
            phraseGerman: "den Bus nehmen",
            phraseVietnamese: "đi bằng xe buýt",
            sentenceEnglish: "I take the bus to work.",
            sentenceVietnamese: "Tôi đi làm bằng xe buýt."
        ),
        PracticeQuestion(
            id: id(2), topic: .caseDative, level: .a1,
            sentence: "Er arbeitet {prep} {det} Bank.",
            preposition: "bei", prepositionOptions: ["aus", "bei", "seit", "um"],
            determiner: "einer", determinerOptions: ["eine", "einen", "einer"],
            article: "ein", nounBase: "die Bank", gender: .feminine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: nil,
            phrase: "bei einer Bank arbeiten", phraseEnglish: "to work for a bank",
            phraseGerman: "eine Bank ist der Arbeitgeber",
            phraseVietnamese: "làm việc cho một ngân hàng",
            sentenceEnglish: "He works for a bank.",
            sentenceVietnamese: "Anh ấy làm việc ở một ngân hàng."
        ),
        PracticeQuestion(
            id: id(3), topic: .caseAccusative, level: .a1,
            sentence: "Das Geschenk ist {prep} {det} Lehrerin.",
            preposition: "für", prepositionOptions: ["aus", "durch", "für", "um"],
            determiner: "die", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Lehrerin", gender: .feminine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: nil,
            phrase: "ein Geschenk für jemanden sein", phraseEnglish: "to be a present for someone",
            phraseGerman: "jemand soll das Geschenk bekommen",
            phraseVietnamese: "là quà cho ai đó",
            sentenceEnglish: "The present is for the teacher.",
            sentenceVietnamese: "Món quà này dành cho cô giáo."
        ),
        PracticeQuestion(
            id: id(4), topic: .caseAccusative, level: .a1,
            sentence: "Wir laufen jeden Morgen {prep} {det} Park.",
            preposition: "durch", prepositionOptions: ["durch", "für", "ohne", "seit"],
            determiner: "den", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Park", gender: .masculine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: nil,
            phrase: "durch den Park laufen", phraseEnglish: "to run through the park",
            phraseGerman: "auf den Wegen im Park laufen",
            phraseVietnamese: "chạy qua công viên",
            sentenceEnglish: "We run through the park every morning.",
            sentenceVietnamese: "Sáng nào chúng tôi cũng chạy bộ qua công viên."
        ),
        PracticeQuestion(
            id: id(5), topic: .caseTwoWay, level: .a1,
            sentence: "Das Bild hängt {prep} {det} Wand.",
            preposition: "an", prepositionOptions: ["an", "aus", "durch", "in"],
            determiner: "der", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Wand", gender: .feminine, plural: false,
            grammaticalCase: .dative, twoWayUse: .place, verbPhrase: nil,
            phrase: "an der Wand hängen", phraseEnglish: "to hang on the wall",
            phraseGerman: "an der Wand fest sein",
            phraseVietnamese: "treo trên tường",
            sentenceEnglish: "The picture is hanging on the wall.",
            sentenceVietnamese: "Bức tranh treo trên tường."
        ),
        PracticeQuestion(
            id: id(6), topic: .caseTwoWay, level: .a2,
            sentence: "Ich hänge das Bild {prep} {det} Wand.",
            preposition: "an", prepositionOptions: ["an", "in", "mit", "zwischen"],
            determiner: "die", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Wand", gender: .feminine, plural: false,
            grammaticalCase: .accusative, twoWayUse: .direction, verbPhrase: nil,
            phrase: "etwas an die Wand hängen", phraseEnglish: "to hang something on the wall",
            phraseGerman: "etwas an der Wand festmachen",
            phraseVietnamese: "treo cái gì lên tường",
            sentenceEnglish: "I'm hanging the picture on the wall.",
            sentenceVietnamese: "Tôi treo bức tranh lên tường."
        ),
        PracticeQuestion(
            id: id(7), topic: .caseGenitive, level: .b1,
            sentence: "Ich kann heute {prep} {det} Grippe nicht arbeiten.",
            preposition: "wegen", prepositionOptions: ["innerhalb", "statt", "trotz", "wegen"],
            determiner: "der", determinerOptions: ["den", "der", "die"],
            article: "der", nounBase: "die Grippe", gender: .feminine, plural: false,
            grammaticalCase: .genitive, twoWayUse: nil, verbPhrase: nil,
            phrase: "wegen der Grippe", phraseEnglish: "because of the flu",
            phraseGerman: "die Grippe ist der Grund",
            phraseVietnamese: "vì bệnh cúm",
            sentenceEnglish: "I can't work today because of the flu.",
            sentenceVietnamese: "Hôm nay tôi không đi làm được vì bị cúm."
        ),
        PracticeQuestion(
            id: id(8), topic: .caseGenitive, level: .b1,
            sentence: "Wir sind {prep} {det} Regens spazieren gegangen.",
            preposition: "trotz", prepositionOptions: ["außerhalb", "innerhalb", "statt", "trotz"],
            determiner: "des", determinerOptions: ["den", "der", "des"],
            article: "der", nounBase: "der Regen", gender: .masculine, plural: false,
            grammaticalCase: .genitive, twoWayUse: nil, verbPhrase: nil,
            phrase: "trotz des Regens", phraseEnglish: "despite the rain",
            phraseGerman: "obwohl es regnet",
            phraseVietnamese: "bất chấp trời mưa",
            sentenceEnglish: "We went for a walk despite the rain.",
            sentenceVietnamese: "Chúng tôi vẫn đi dạo dù trời mưa."
        ),
        PracticeQuestion(
            id: id(9), topic: .verbAccusative, level: .a2,
            sentence: "Ich warte schon lange {prep} {det} Bus.",
            preposition: "auf", prepositionOptions: ["auf", "für", "um", "über"],
            determiner: "den", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Bus", gender: .masculine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: "warten auf",
            sentenceEnglish: "I've been waiting for the bus for a long time.",
            sentenceVietnamese: "Tôi đợi xe buýt lâu lắm rồi."
        ),
        PracticeQuestion(
            id: id(10), topic: .verbAccusative, level: .a2,
            sentence: "Ich denke oft {prep} {det} Großeltern.",
            preposition: "an", prepositionOptions: ["an", "auf", "für", "um"],
            determiner: "meine", determinerOptions: ["meine", "meinem", "meinen"],
            article: "mein", nounBase: "die Großeltern", gender: .neuter, plural: true,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: "denken an",
            sentenceEnglish: "I often think of my grandparents.",
            sentenceVietnamese: "Tôi thường nghĩ đến ông bà tôi."
        ),
        PracticeQuestion(
            id: id(11), topic: .verbDative, level: .b1,
            sentence: "Viele Schüler nehmen {prep} {det} Ausflug teil.",
            preposition: "an", prepositionOptions: ["an", "auf", "für", "über"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Ausflug", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: "teilnehmen an",
            sentenceEnglish: "Many pupils are taking part in the trip.",
            sentenceVietnamese: "Nhiều học sinh tham gia chuyến dã ngoại."
        ),
        PracticeQuestion(
            id: id(12), topic: .verbDative, level: .a2,
            sentence: "Eine Touristin hat mich {prep} {det} Weg gefragt.",
            preposition: "nach", prepositionOptions: ["an", "mit", "nach", "von"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Weg", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: "fragen nach",
            sentenceEnglish: "A tourist asked me the way.",
            sentenceVietnamese: "Một nữ du khách đã hỏi đường tôi."
        ),
        PracticeQuestion(
            id: id(13), topic: .nounPreposition, level: .b1,
            sentence: "Ich habe Mitleid {prep} {det} Hund.",
            preposition: "mit", prepositionOptions: ["an", "mit", "zu", "über"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Hund", gender: .masculine, plural: false,
            grammaticalCase: .dative, twoWayUse: nil, verbPhrase: "Mitleid mit",
            sentenceEnglish: "I feel sorry for the dog.",
            sentenceVietnamese: "Tôi thấy thương con chó."
        ),
        PracticeQuestion(
            id: id(14), topic: .nounPreposition, level: .b1,
            sentence: "Er übernimmt die Verantwortung {prep} {det} Fehler.",
            preposition: "für", prepositionOptions: ["an", "auf", "für", "um"],
            determiner: "den", determinerOptions: ["dem", "den", "der"],
            article: "der", nounBase: "der Fehler", gender: .masculine, plural: false,
            grammaticalCase: .accusative, twoWayUse: nil, verbPhrase: "Verantwortung für",
            sentenceEnglish: "He takes responsibility for the mistake.",
            sentenceVietnamese: "Anh ấy nhận trách nhiệm về lỗi đó."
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
                let wrong = question.determinerOptions.first { $0 != question.determiner } ?? ""
                return PracticeAnswer(
                    id: UUID(),
                    questionID: question.id,
                    roundID: UUID(),
                    chosenPreposition: question.preposition,
                    chosenDeterminer: isWrong ? wrong : question.determiner,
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
