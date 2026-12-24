import Foundation
import Testing
@testable import Randnotiz

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    calendar.firstWeekday = 2
    return calendar
}()

/// Thursday, 24 December 2026, 13:00 in Berlin.
private let now = PostgresDates.timestamp(from: "2026-12-24T12:00:00+00:00")!

private func result(
    _ correct: Bool,
    topic: PracticeTopic = .caseDative,
    preposition: String = "mit",
    phrase: String? = nil,
    level: PracticeLevel = .a1,
    question: UUID = UUID(),
    daysAgo: Double = 1,
    retry: Bool = false
) -> PracticeResult {
    PracticeResult(
        id: UUID(), questionID: question, topic: topic, level: level, preposition: preposition,
        verbPhrase: phrase, isCorrect: correct, isRetry: retry,
        answeredAt: now.addingTimeInterval(-daysAgo * 86_400)
    )
}

private func event(_ rule: String, entry: UUID = UUID(), daysAgo: Double = 1, artifact: Bool = false) -> ErrorEvent {
    ErrorEvent(
        id: UUID(), userID: UUID(), entryID: entry, category: .kasus, ruleID: rule,
        entryErrorCount: 1, entryWordCount: 20, inputMethod: .typed, possibleSTTArtifact: artifact,
        transcriptEditRatio: nil, promptVersion: "test", createdAt: now.addingTimeInterval(-daysAgo * 86_400)
    )
}

struct WeeklyAccuracyTests {
    @Test func weeksWithoutAnswersHaveNoPointAndRetriesDoNotCount() {
        let weeks = PracticeTrends.weeklyAccuracy([
            result(true, daysAgo: 0),
            result(true, daysAgo: 3), // Monday of the same week
            result(false, daysAgo: 1),
            result(false, daysAgo: 1, retry: true),
            result(false, daysAgo: 4), // Sunday of the week before
            result(true, daysAgo: 21),
        ], calendar: calendar)
        #expect(weeks.map { PostgresDates.dayString(from: $0.weekStart, calendar: calendar) }
            == ["2026-11-30", "2026-12-14", "2026-12-21"])
        #expect(weeks.map(\.correct) == [1, 0, 2])
        #expect(weeks.map(\.answered) == [1, 1, 3])
        #expect(weeks[1].share == 0)
    }

    @Test func onlyRetriesGiveNoWeek() {
        #expect(PracticeTrends.weeklyAccuracy([result(true, retry: true)], calendar: calendar).isEmpty)
    }
}

struct MissedPairTests {
    private func pairs(_ results: [PracticeResult]) -> [MissedPair] {
        PracticeTrends.missedPairs(results, now: now)
    }

    @Test func theMostMissedComesFirst() {
        let missed = pairs([
            result(false, topic: .verbAccusative, preposition: "über", phrase: "sich freuen über"),
            result(false, topic: .verbAccusative, preposition: "über", phrase: "sich freuen über", daysAgo: 3),
            result(true, topic: .verbAccusative, preposition: "über", phrase: "sich freuen über", daysAgo: 4),
            result(false),
            result(true, preposition: "bei"),
        ])
        #expect(missed.map(\.pair.name) == ["sich freuen über", "mit"])
        #expect(missed[0].missed == 2)
        #expect(missed[0].answered == 3)
    }

    @Test func theSamePrepositionInTwoTopicsStaysApart() {
        let missed = pairs([
            result(false, topic: .caseTwoWay, preposition: "auf"),
            result(false, topic: .verbAccusative, preposition: "auf", phrase: "warten auf"),
            result(false, topic: .verbAccusative, preposition: "auf", phrase: "achten auf"),
        ])
        #expect(Set(missed.map(\.pair.name)) == ["auf", "warten auf", "achten auf"])
    }

    @Test func threeRightAnswersInARowTakeAPairOffTheList() {
        let start = [result(false, daysAgo: 5), result(true, daysAgo: 4), result(true, daysAgo: 3, retry: true)]
        #expect(pairs(start).count == 1)
        #expect(pairs(start + [result(true, daysAgo: 2)]).isEmpty)
        // A new mistake brings it back.
        #expect(pairs(start + [result(true, daysAgo: 2), result(false, daysAgo: 1)]).count == 1)
    }

    @Test func oldMistakesAndRetriesDoNotCount() {
        #expect(pairs([result(false, daysAgo: 31), result(false, retry: true)]).isEmpty)
    }

    @Test func thePairRemembersItsMissedQuestionsAndTheirHighestLevel() throws {
        let missedQuestion = UUID()
        let pair = try #require(pairs([
            result(false, level: .b1, question: missedQuestion),
            result(false, level: .a2, question: missedQuestion),
            result(true, level: .b2),
        ]).first?.pair)
        #expect(pair.level == .b1)
        #expect(pair.missedQuestionIDs == [missedQuestion])
    }
}

struct PracticeComparisonTests {
    private let syllabus = PracticeSyllabus.shared

    private func compare(_ results: [PracticeResult], _ events: [ErrorEvent], entries: Int = 12) -> [PracticeComparison] {
        PracticeTrends.comparisons(
            results: results,
            events: events,
            correctedEntryDates: Array(repeating: now.addingTimeInterval(-86_400), count: entries),
            now: now
        )
    }

    private func answers(_ correct: Int, of total: Int, topic: PracticeTopic = .caseDative) -> [PracticeResult] {
        (0..<total).map { result($0 < correct, topic: topic) }
    }

    @Test func rightInPracticeButWrongInTheJournal() throws {
        let entry = UUID()
        let row = try #require(compare(answers(9, of: 10), [
            event("kasus.dativ.mit", entry: entry),
            event("kasus.dativ.praeposition", entry: entry),
            event("kasus.dativ.mit"),
            event("kasus.dativ.mit", daysAgo: 31),
            event("kasus.dativ.mit", artifact: true),
            event("genus.chen"),
        ]).first)
        #expect(row.topics == [.caseDative])
        #expect(row.share == 0.9)
        #expect(row.journalMistakes == 2)
        #expect(row.journalEntries == 12)
        #expect(row.isOnlyRightInPractice)
    }

    @Test func aLowScoreOrACleanJournalIsNoGap() {
        #expect(compare(answers(7, of: 10), [event("kasus.dativ.mit")]).map(\.isOnlyRightInPractice) == [false])
        #expect(compare(answers(10, of: 10), []).map(\.isOnlyRightInPractice) == [false])
    }

    @Test func tooFewAnswersOrNoJournalShowNothing() {
        #expect(compare(answers(9, of: 9), [event("kasus.dativ.mit")]).isEmpty)
        #expect(compare(answers(10, of: 10), [], entries: 0).isEmpty)
    }

    /// The journal rules for verbs do not say which case was meant.
    @Test func bothVerbTopicsShareOneRow() {
        let rows = compare(
            answers(5, of: 5, topic: .verbAccusative) + answers(4, of: 5, topic: .verbDative),
            [event("verbprep.kasus")]
        )
        #expect(rows.map(\.topics) == [[.verbAccusative, .verbDative]])
        #expect(rows.first?.answered == 10)
        #expect(rows.first?.journalMistakes == 1)
    }

    /// "kasus.genitiv" also covers possession, and nouns have no journal rule.
    @Test func topicsTheJournalCannotJudgeAreLeftOut() {
        let results = answers(10, of: 10, topic: .caseGenitive) + answers(10, of: 10, topic: .nounPreposition)
        #expect(compare(results, [event("kasus.genitiv")]).isEmpty)
    }

    @Test func gapsComeFirst() {
        let rows = compare(
            answers(5, of: 10) + answers(10, of: 10, topic: .caseTwoWay),
            [event("kasus.dativ.mit"), event("kasus.dativ.mit"), event("kasus.wechselpraeposition")]
        )
        #expect(rows.map(\.topics) == [[.caseTwoWay], [.caseDative]])
    }
}

struct PracticePairRoundTests {
    private func question(_ number: Int, preposition: String = "mit") -> PracticeQuestion {
        PracticeQuestion(
            id: UUID(), topic: .caseDative, level: .a1, sentence: "Satz \(number) {prep} {det} Bus.",
            preposition: preposition, prepositionOptions: [preposition, "a", "b", "c"],
            determiner: "dem", determinerOptions: ["dem", "den", "der"], article: "der", nounBase: "der Bus",
            gender: .masculine, plural: false, grammaticalCase: .dative, twoWayUse: nil, verbPhrase: nil
        )
    }

    private func pair(missed: Set<UUID> = []) -> PracticePair {
        PracticePair(topic: .caseDative, preposition: "mit", verbPhrase: nil, level: .a1, missedQuestionIDs: missed)
    }

    /// If every answer were "mit", nobody would have to think.
    @Test func halfTheRoundIsThePairAndMissedQuestionsAreIn() {
        let own = (0..<20).map { question($0) }
        let others = (0..<10).map { question($0, preposition: "bei") }
        let missed = Set(own.suffix(3).map(\.id))
        let round = pair(missed: missed).round(from: own, others: others)
        #expect(round.count == 10)
        #expect(round.count { $0.preposition == "mit" } == 5)
        #expect(missed.isSubset(of: round.map(\.id)))
    }

    @Test func fewOthersLeaveRoomForMoreOfThePair() {
        let own = (0..<20).map { question($0) }
        let round = pair().round(from: own, others: [question(1, preposition: "bei"), own[0]])
        #expect(round.count == 10)
        #expect(Set(round.map(\.id)).count == 10)
        #expect(round.count { $0.preposition == "mit" } == 9)
    }

    @Test func withoutQuestionsOfThePairThereIsNoRound() {
        #expect(pair().round(from: [], others: [question(1, preposition: "bei")]).isEmpty)
    }
}

struct MockPracticeResultsTests {
    private func answer(_ question: PracticeQuestion, correct: Bool, daysAgo: Double = 0) -> PracticeAnswer {
        PracticeAnswer(
            id: UUID(), questionID: question.id, roundID: UUID(), chosenPreposition: question.preposition,
            chosenDeterminer: correct ? question.determiner : "x", prepositionCorrect: true,
            determinerCorrect: correct, isRetry: false, answeredAt: .now.addingTimeInterval(-daysAgo * 86_400)
        )
    }

    @Test func resultsLeaveOutOldAnswersAndReportedQuestions() async throws {
        let backend = MockBackend(options: .init(latency: .zero), seeded: false)
        let questions = MockPracticeData.questions
        try await backend.saveAnswers([
            answer(questions[8], correct: false), answer(questions[1], correct: true),
            answer(questions[2], correct: true, daysAgo: 10),
        ])
        try await backend.report(.init(questionID: questions[1].id, reason: .unnatural, comment: ""))
        let results = try await backend.practiceResults(since: .now.addingTimeInterval(-5 * 86_400))
        #expect(results.map(\.verbPhrase) == ["warten auf"])
        #expect(results.map(\.isCorrect) == [false])
    }

    @Test func aPairRoundStartsWithThePair() async throws {
        let backend = MockBackend(options: .init(latency: .zero), seeded: false)
        let pair = PracticePair(
            topic: .verbAccusative, preposition: "auf", verbPhrase: "warten auf", level: .a2, missedQuestionIDs: []
        )
        let round = try await backend.loadRound(.pair(pair), level: .a1)
        #expect(round.map(\.verbPhrase) == ["warten auf"])
        #expect(try await backend.loadRound(.pair(pair), level: .b1).count == 2)
    }
}

@MainActor
struct PracticeTrendsModelTests {
    @Test func aRoundFromTrendsUpdatesTheResults() async throws {
        let backend = MockBackend(options: .init(latency: .zero), seeded: false)
        let file = URL.temporaryDirectory.appending(path: "practice-trends-test-\(UUID().uuidString).json")
        let answers = PracticeAnswerSync(repository: backend, store: PendingAnswerStore(file: file))
        let model = PracticeTrendsModel(repository: backend, answers: answers)
        await model.load()
        #expect(model.phase == .loaded)
        #expect(model.results.isEmpty)

        await model.home.start(.topic(.caseDative))
        let session = try #require(model.home.session)
        let question = try #require(session.round.current?.question)
        session.choosePreposition("wrong")
        try await Task.sleep(for: .milliseconds(500))
        session.chooseDeterminer(question.determiner)
        model.home.session = nil
        await model.roundClosed()
        #expect(model.missedPairs.map(\.pair.preposition) == [question.preposition])
    }

    @Test func offlineKeepsWhatWasLoaded() async {
        let backend = MockBackend(options: .init(latency: .zero, simulatePracticeOffline: true), seeded: false)
        let file = URL.temporaryDirectory.appending(path: "practice-trends-test-\(UUID().uuidString).json")
        let model = PracticeTrendsModel(
            repository: backend, answers: PracticeAnswerSync(repository: backend, store: PendingAnswerStore(file: file))
        )
        await model.load()
        #expect(model.phase == .failed)
        await backend.setOptions(.init(latency: .zero))
        await model.load()
        #expect(model.phase == .loaded)
        await backend.setOptions(.init(latency: .zero, simulatePracticeOffline: true))
        await model.load()
        #expect(model.phase == .loaded)
    }
}

struct PracticeResultRowTests {
    @Test func decodesAnswersWithTheirQuestion() throws {
        let json = """
        [{"id":"a0000001-0000-4000-8000-000000000001","question_id":"c0000000-0000-4000-8000-000000000009",
          "preposition_correct":true,"determiner_correct":false,"is_retry":false,
          "answered_at":"2026-12-20T10:00:00.5+00:00",
          "question":{"topic":"verb_accusative","level":"A2","preposition":"auf","verb_phrase":"warten auf"}},
         {"id":"a0000001-0000-4000-8000-000000000002","question_id":"c0000000-0000-4000-8000-000000000001",
          "preposition_correct":true,"determiner_correct":true,"is_retry":true,
          "answered_at":"2026-12-20T10:00:00+00:00","question":null},
         {"id":"a0000001-0000-4000-8000-000000000003","question_id":"c0000000-0000-4000-8000-000000000002",
          "preposition_correct":true,"determiner_correct":true,"is_retry":false,
          "answered_at":"2026-12-20T10:00:00+00:00",
          "question":{"topic":"from_the_future","level":"C1","preposition":"auf","verb_phrase":null}}]
        """
        // A retired question arrives as null, and an unknown topic is skipped.
        let results = try JSONDecoder().decode([PracticeResultRow].self, from: Data(json.utf8)).compactMap { try $0.result() }
        #expect(results.count == 1)
        #expect(results.first?.verbPhrase == "warten auf")
        #expect(results.first?.isCorrect == false)
    }
}
