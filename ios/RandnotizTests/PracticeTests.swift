import Foundation
import Testing
@testable import Randnotiz

private func question(_ start: String) throws -> PracticeQuestion {
    try #require(MockPracticeData.questions.first { $0.sentence.hasPrefix(start) })
}

struct PracticeQuestionTests {
    @Test func finishedSentences() throws {
        let bus = try question("Ich warte")
        #expect(bus.textBeforeGaps == "Ich warte schon lange ")
        #expect(bus.noun == "Bus")
        #expect(bus.finishedSentence == "Ich warte schon lange auf den Bus.")
        #expect(bus.contraction == nil)

        let trip = try question("Viele Schüler")
        #expect(trip.contraction == "am")
        #expect(trip.finishedSentence == "Viele Schüler nehmen am Ausflug teil.")
    }

    @Test func decodesAServerRow() throws {
        let json = """
        {"id":"c0000000-0000-4000-8000-000000000001","topic":"case_two_way","level":"A2",
         "sentence":"Ich hänge das Bild {prep} {det} Wand.","preposition":"an",
         "preposition_options":["an","in","mit","zwischen"],"determiner":"die",
         "determiner_options":["den","der","die"],"article":"der","noun_base":"die Wand","gender":"f",
         "plural":false,"grammatical_case":"accusative","two_way_use":"direction","verb_phrase":null,
         "phrase":"etwas an die Wand hängen","phrase_en":"to hang something on the wall","phrase_de":"x",
         "phrase_vi":"treo cái gì lên tường",
         "sentence_en":"I'm hanging the picture on the wall.","sentence_vi":"Tôi treo bức tranh lên tường.",
         "source":"curated","status":"active","sentence_key":"x","generation_run_id":null,
         "created_at":"2026-12-24T09:00:00+00:00","updated_at":"2026-12-24T09:00:00+00:00"}
        """
        let decoded = try JSONDecoder().decode(PracticeQuestion.self, from: Data(json.utf8))
        #expect(decoded.topic == .caseTwoWay)
        #expect(decoded.twoWayUse == .direction)
        #expect(decoded.phraseEnglish == "to hang something on the wall")
        #expect(decoded.phraseVietnamese == "treo cái gì lên tường")
        #expect(decoded.sentenceEnglish == "I'm hanging the picture on the wall.")
        #expect(decoded.sentenceVietnamese == "Tôi treo bức tranh lên tường.")
        #expect(decoded.finishedSentence == "Ich hänge das Bild an die Wand.")
    }

    @Test func reportsNeedACommentOnlyForOther() {
        var report = PracticeReport(questionID: UUID(), reason: .unnatural, comment: "")
        #expect(report.canBeSent)
        report.reason = .other
        report.comment = "  \n"
        #expect(!report.canBeSent)
        report.comment = "Tippfehler"
        #expect(report.canBeSent)
        report.comment = String(repeating: "a", count: 501)
        #expect(!report.canBeSent)
    }
}

struct PracticeRoundTests {
    private func round() -> PracticeRound {
        PracticeRound(questions: Array(MockPracticeData.questions.prefix(3)), choice: .mixed)
    }

    /// Answers the current question and goes on. Returns the answer to save.
    @discardableResult
    private func play(_ round: inout PracticeRound, prepositionRight: Bool = true, determinerRight: Bool = true) throws -> PracticeAnswer {
        let item = try #require(round.current)
        let question = item.question
        round.choosePreposition(prepositionRight
            ? question.preposition
            : try #require(item.prepositionOptions.first { $0 != question.preposition }))
        let choice = determinerRight
            ? question.determiner
            : try #require(item.determinerOptions.first { $0 != question.determiner })
        let answer = round.chooseDeterminer(choice)
        return try #require(answer)
    }

    @Test func aQuestionCountsOnlyWhenBothStepsAreRight() throws {
        var round = round()
        try play(&round)
        round.advance()
        let second = try play(&round, prepositionRight: false)
        #expect(!second.prepositionCorrect && second.determinerCorrect)
        round.advance()
        #expect(round.isLastQuestion)
        let third = try play(&round, determinerRight: false)
        #expect(third.prepositionCorrect && !third.determinerCorrect)
        round.advance()

        #expect(round.isOver)
        #expect(round.correctCount == 1)
        #expect(round.countedCount == 3)
        #expect(round.missed.count == 2)
    }

    @Test func onlyTheFirstTapOfAStepCounts() throws {
        var round = round()
        let question = try #require(round.current?.question)
        let tooEarly = round.chooseDeterminer(question.determiner)
        #expect(tooEarly == nil)
        round.advance()
        #expect(round.index == 0)

        round.choosePreposition("wrong")
        round.choosePreposition(question.preposition)
        #expect(round.current?.chosenPreposition == "wrong")
        let first = round.chooseDeterminer(question.determiner)
        let second = round.chooseDeterminer(question.determiner)
        #expect(first != nil)
        #expect(second == nil)
    }

    @Test func aReportedQuestionLeavesTheScore() throws {
        var round = round()
        try play(&round, prepositionRight: false)
        round.markCurrentReported()
        round.advance()
        try play(&round)
        round.advance()
        try play(&round)
        round.advance()
        #expect(round.correctCount == 2)
        #expect(round.countedCount == 2)
        #expect(round.reportedCount == 1)
        #expect(round.retryRound() == nil)
    }

    @Test func theRetryRoundHasOnlyTheMissedQuestions() throws {
        var round = round()
        try play(&round, determinerRight: false)
        let missed = round.current?.question
        round.advance()
        try play(&round)
        round.advance()
        try play(&round)
        round.advance()

        var retry = try #require(round.retryRound())
        #expect(retry.items.map(\.question) == [missed])
        #expect(retry.id != round.id)
        let answer = try play(&retry)
        #expect(answer.isRetry)
    }

    @Test func shufflingKeepsEveryOption() {
        for item in round().items {
            #expect(item.prepositionOptions.sorted() == item.question.prepositionOptions.sorted())
            #expect(item.determinerOptions.sorted() == item.question.determinerOptions.sorted())
        }
    }
}

struct PracticeMistakeTests {
    private func mistake(_ start: String, _ preposition: String, _ determiner: String) throws -> PracticeRound.Mistake? {
        var round = PracticeRound(questions: [try question(start)], choice: .mixed)
        round.choosePreposition(preposition)
        #expect(round.current?.mistake == nil)
        _ = round.chooseDeterminer(determiner)
        return round.current?.mistake
    }

    @Test func onlyTheWrongWordIsCorrected() throws {
        #expect(try mistake("Ich warte", "auf", "den") == nil)
        #expect(try mistake("Ich warte", "für", "den") == .init(before: nil, wrong: "für", right: "auf", after: "den"))
        #expect(try mistake("Ich warte", "auf", "dem") == .init(before: "auf", wrong: "dem", right: "den", after: nil))
        #expect(try mistake("Ich warte", "für", "dem") == .init(before: nil, wrong: "für dem", right: "auf den", after: nil))
    }

    @Test func contractionsAreCorrectedAsAWhole() throws {
        #expect(try mistake("Viele Schüler", "in", "dem") == .init(before: nil, wrong: "im", right: "am", after: nil))
        #expect(try mistake("Viele Schüler", "an", "den") == .init(before: nil, wrong: "an den", right: "am", after: nil))
    }
}

struct PracticeExplanationTests {
    private func lines(_ start: String, _ language: AppLanguage) throws -> [String] {
        PracticeExplanation.lines(for: try question(start), in: language)
    }

    @Test func everyTemplateInEveryLanguage() throws {
        #expect(try lines("Ich warte", .english) == ["“warten” goes with “auf” + accusative. der Bus → den Bus"])
        #expect(try lines("Ich warte", .german) == ["„warten“ steht mit „auf“ + Akkusativ. der Bus → den Bus"])
        #expect(try lines("Ich warte", .vietnamese) == ["“warten” đi với “auf” + Akkusativ. der Bus → den Bus"])
        #expect(try lines("Ich hänge", .english) == ["Wohin? Movement towards a place takes the accusative. die Wand (accusative)"])
        #expect(try lines("Ich hänge", .german) == ["Wohin? Bei einer Richtung steht der Akkusativ. die Wand (Akkusativ)"])
        #expect(try lines("Ich hänge", .vietnamese) == ["Wohin? Chỉ hướng di chuyển đến đâu thì dùng Akkusativ. die Wand (Akkusativ)"])
        #expect(try lines("Das Bild hängt", .english) == ["Wo? A fixed place takes the dative. die Wand → der Wand"])
        #expect(try lines("Das Bild hängt", .german) == ["Wo? Bei einem Ort steht der Dativ. die Wand → der Wand"])
        #expect(try lines("Das Bild hängt", .vietnamese) == ["Wo? Chỉ vị trí cố định thì dùng Dativ. die Wand → der Wand"])
        #expect(try lines("Wir sind", .english) == ["“trotz” takes the genitive. der Regen → des Regens"])
        #expect(try lines("Wir sind", .german) == ["„trotz“ steht mit Genitiv. der Regen → des Regens"])
        #expect(try lines("Wir sind", .vietnamese) == ["“trotz” đi với Genitiv. der Regen → des Regens"])
        #expect(try lines("Ich habe Mitleid", .english) == ["“Mitleid” goes with “mit” + dative. der Hund → dem Hund"])
        #expect(try lines("Ich habe Mitleid", .german) == ["„Mitleid“ steht mit „mit“ + Dativ. der Hund → dem Hund"])
    }

    @Test func articlesOtherThanDer() throws {
        #expect(try lines("Er arbeitet", .english) == ["“bei” takes the dative. eine Bank → einer Bank"])
        #expect(try lines("Ich denke", .english) == ["“denken” goes with “an” + accusative. meine Großeltern (accusative)"])
    }

    @Test func theWholePhraseIsExplained() throws {
        func meaning(_ start: String, _ language: AppLanguage) throws -> PracticeExplanation.Meaning? {
            PracticeExplanation.meaning(of: try question(start), in: language)
        }
        #expect(try meaning("Ich fahre", .english) == .init(phrase: "mit dem Bus fahren", meaning: "to go by bus"))
        #expect(try meaning("Ich fahre", .german) == .init(phrase: "mit dem Bus fahren", meaning: "den Bus nehmen"))
        #expect(try meaning("Ich fahre", .vietnamese) == .init(phrase: "mit dem Bus fahren", meaning: "đi bằng xe buýt"))
        #expect(try meaning("Ich warte", .vietnamese) == .init(phrase: "warten auf", meaning: "chờ, đợi"))
        #expect(try meaning("Ich warte", .english) == .init(phrase: "warten auf", meaning: "to wait for"))
        #expect(try meaning("Ich habe Mitleid", .english) == .init(phrase: "Mitleid mit", meaning: "pity for, sympathy for"))
    }

    @Test func withoutAStoredPhraseThePrepositionIsExplained() throws {
        var bus = try question("Ich fahre")
        bus.phrase = nil
        #expect(PracticeExplanation.meaning(of: bus, in: .english) == .init(phrase: "mit", meaning: "with, by (transport)"))
    }

    @Test func theSentenceIsTranslatedIntoTheInterfaceLanguage() throws {
        let bus = try question("Ich warte")
        #expect(PracticeExplanation.translation(of: bus, in: .english) == "I've been waiting for the bus for a long time.")
        #expect(PracticeExplanation.translation(of: bus, in: .vietnamese) == "Tôi đợi xe buýt lâu lắm rồi.")
        // The sentence is German already, so there is nothing to show.
        #expect(PracticeExplanation.translation(of: bus, in: .german) == nil)
    }

    @Test func withoutAStoredTranslationThereIsNone() throws {
        var bus = try question("Ich warte")
        bus.sentenceEnglish = nil
        #expect(PracticeExplanation.translation(of: bus, in: .english) == nil)
    }

    @Test func contractionLine() throws {
        #expect(try lines("Viele Schüler", .german) == [
            "„teilnehmen“ steht mit „an“ + Dativ. der Ausflug → dem Ausflug",
            "an + dem = am",
        ])
    }
}

struct TopicSuggestionTests {
    private let day: TimeInterval = 86_400

    @Test func theMostFrequentJournalMistakeWins() {
        let stats = [
            PracticeTopicStats(topic: .caseDative, journalEntries: 1, lastJournalMistake: .now),
            PracticeTopicStats(topic: .caseTwoWay, journalEntries: 3, lastJournalMistake: .now - day),
            PracticeTopicStats(topic: .verbDative, answered: 20, correct: 2),
        ]
        #expect(TopicSuggestion.suggest(from: stats, level: .b1) == .init(topic: .caseTwoWay, reason: .journal(entries: 3)))
    }

    @Test func aTieGoesToTheMostRecentMistake() {
        let stats = [
            PracticeTopicStats(topic: .caseDative, journalEntries: 2, lastJournalMistake: .now - day),
            PracticeTopicStats(topic: .verbDative, journalEntries: 2, lastJournalMistake: .now),
        ]
        #expect(TopicSuggestion.suggest(from: stats, level: .b1)?.topic == .verbDative)
    }

    @Test func closedTopicsAreNotSuggested() {
        let stats = [PracticeTopicStats(topic: .caseGenitive, journalEntries: 5, lastJournalMistake: .now)]
        #expect(TopicSuggestion.suggest(from: stats, level: .a2) == .init(topic: .caseDative, reason: .startingPoint))
    }

    @Test func thenTheLowestScoreWithEnoughAnswers() {
        let stats = [
            PracticeTopicStats(topic: .caseDative, answered: 20, correct: 18),
            PracticeTopicStats(topic: .caseAccusative, answered: 10, correct: 7),
            PracticeTopicStats(topic: .caseTwoWay, answered: 9, correct: 0),
        ]
        #expect(TopicSuggestion.suggest(from: stats, level: .a1) == .init(topic: .caseAccusative, reason: .tricky))
    }

    @Test func withoutDataTheFirstUntouchedTopic() {
        #expect(TopicSuggestion.suggest(from: [], level: .a1) == .init(topic: .caseDative, reason: .startingPoint))
        let stats = [PracticeTopicStats(topic: .caseDative, answered: 4, correct: 4)]
        #expect(TopicSuggestion.suggest(from: stats, level: .a1)?.topic == .caseAccusative)
    }
}

struct PracticeSyllabusTests {
    @Test func topicsOpenByLevel() {
        #expect(PracticeSyllabus.shared.openTopics(at: .a1) == [.caseDative, .caseAccusative, .caseTwoWay])
        #expect(PracticeSyllabus.shared.openTopics(at: .a2).count == 5)
        #expect(PracticeSyllabus.shared.openTopics(at: .b1).count == 7)
        #expect(PracticeSyllabus.shared.firstLevel(of: .nounPreposition) == .b1)
    }

    @Test func names() {
        #expect(PracticeSyllabus.shared.name(of: .caseTwoWay, in: .english) == "Two-way prepositions")
        #expect(PracticeSyllabus.shared.name(of: .caseTwoWay, in: .german) == "Wechselpräpositionen")
        #expect(PracticeSyllabus.shared.prepositions(of: .caseTwoWay, upTo: .a1) == ["in", "an", "auf"])
    }
}

struct PracticeAnswerSyncTests {
    private func answer() -> PracticeAnswer {
        PracticeAnswer(
            id: UUID(), questionID: MockPracticeData.questions[0].id, roundID: UUID(),
            chosenPreposition: "mit", chosenDeterminer: "dem", prepositionCorrect: true,
            determinerCorrect: true, isRetry: false, answeredAt: .now
        )
    }

    private func temporaryFile() -> URL {
        URL.temporaryDirectory.appending(path: "practice-test-\(UUID().uuidString).json")
    }

    @Test func answersWaitOfflineSurviveARestartAndAreSentOnce() async throws {
        let backend = MockBackend(options: .init(latency: .zero, simulatePracticeOffline: true), seeded: false)
        let file = temporaryFile()
        let first = answer(), second = answer()
        let sync = PracticeAnswerSync(repository: backend, store: PendingAnswerStore(file: file))
        await sync.submit(first)
        await sync.submit(second)
        #expect(await backend.practiceAnswers.isEmpty)

        // A new store reads the same file, as after a restart.
        let restarted = PendingAnswerStore(file: file)
        #expect(await restarted.all.map(\.id) == [first.id, second.id])
        await backend.setOptions(.init(latency: .zero))
        let newSync = PracticeAnswerSync(repository: backend, store: restarted)
        #expect(await newSync.sendPending())
        #expect(await newSync.sendPending())
        #expect(await backend.practiceAnswers.map(\.id) == [first.id, second.id])
        #expect(await PendingAnswerStore(file: file).all.isEmpty)
    }

    @Test func signingOutDropsWaitingAnswers() async {
        let file = temporaryFile()
        let store = PendingAnswerStore(file: file)
        await store.add(answer())
        await store.clear()
        #expect(await store.all.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path()))
    }
}

struct MockPracticeTests {
    private let backend = MockBackend(options: .init(latency: .zero), seeded: false)

    @Test func everyTopicHasQuestions() async throws {
        for topic in PracticeTopic.allCases {
            #expect(try await backend.loadRound(.topic(topic), level: .b2).count == 2)
        }
        #expect(try await backend.loadRound(.topic(.caseGenitive), level: .a2).isEmpty)
        #expect(try await backend.loadRound(.mixed, level: .b2).count == 10)
    }

    @Test func reportedQuestionsDisappear() async throws {
        let reported = try question("Ich warte")
        try await backend.report(.init(questionID: reported.id, reason: .unnatural, comment: ""))
        #expect(try await !backend.loadRound(.topic(.verbAccusative), level: .b2).contains(reported))
    }

    @Test func theLevelIsRemembered() async throws {
        #expect(try await backend.practiceLevel() == nil)
        try await backend.setPracticeLevel(.b1)
        #expect(try await backend.practiceLevel() == .b1)
    }
}

struct PracticeRowTests {
    @Test func overviewRow() throws {
        let json = """
        [{"topic":"case_dative","journal_entries":2,"last_journal_at":"2026-12-20T10:00:00.5+00:00","answered":20,"correct":17},
         {"topic":"verb_dative","journal_entries":0,"last_journal_at":null,"answered":0,"correct":0},
         {"topic":"from_the_future","journal_entries":0,"last_journal_at":null,"answered":0,"correct":0}]
        """
        let stats = try JSONDecoder().decode([PracticeOverviewRow].self, from: Data(json.utf8)).compactMap { try $0.stats() }
        #expect(stats.map(\.topic) == [.caseDative, .verbDative])
        #expect(stats[0].lastJournalMistake != nil)
        #expect(stats[0].correct == 17)
        #expect(stats[1].lastJournalMistake == nil)
    }

    @Test func answerAndReportBodies() throws {
        let answer = PracticeAnswer(
            id: UUID(), questionID: UUID(), roundID: UUID(), chosenPreposition: "für", chosenDeterminer: "den",
            prepositionCorrect: false, determinerCorrect: true, isRetry: false,
            answeredAt: Date(timeIntervalSince1970: 0)
        )
        let body = try JSONEncoder().encode(PracticeAnswerInsert(userID: UUID(), answer: answer))
        let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(object.keys) == [
            "id", "user_id", "question_id", "round_id", "chosen_preposition", "chosen_determiner",
            "preposition_correct", "determiner_correct", "is_retry", "answered_at",
        ])
        #expect(object["answered_at"] as? String == "1970-01-01T00:00:00.000Z")

        let report = PracticeReport(questionID: UUID(), reason: .severalAnswers, comment: " \n")
        #expect(PracticeReportInsert(userID: UUID(), report: report).comment == nil)
        #expect(PracticeReportInsert(userID: UUID(), report: report).reason == "several_answers")
    }
}
