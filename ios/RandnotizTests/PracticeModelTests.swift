import Foundation
import Testing
@testable import Randnotiz

@MainActor
struct PracticeModelTests {
    private func makeServices(offline: Bool = false, noQuestions: Bool = false) -> (MockBackend, PracticeAnswerSync) {
        let backend = MockBackend(
            options: .init(latency: .zero, simulatePracticeOffline: offline, simulateNoPracticeQuestions: noQuestions),
            seeded: false
        )
        let file = URL.temporaryDirectory.appending(path: "practice-model-test-\(UUID().uuidString).json")
        return (backend, PracticeAnswerSync(repository: backend, store: PendingAnswerStore(file: file)))
    }

    private func makeSession(_ backend: MockBackend, _ answers: PracticeAnswerSync) -> PracticeSession {
        PracticeSession(
            questions: Array(MockPracticeData.questions.prefix(2)),
            choice: .topic(.caseDative),
            level: .b1,
            repository: backend,
            answers: answers,
            stepPause: .zero
        )
    }

    private func answer(_ session: PracticeSession, correctly: Bool) throws {
        let item = try #require(session.round.current)
        session.choosePreposition(correctly ? item.question.preposition : "wrong")
        session.chooseDeterminer(item.question.determiner)
    }

    // MARK: Home

    @Test func theFirstVisitAsksForTheLevelOnce() async throws {
        let (backend, answers) = makeServices()
        let model = PracticeHomeModel(repository: backend, answers: answers)
        await model.load()
        #expect(model.phase == .loaded)
        #expect(model.showsLevelSheet)
        #expect(model.level == .a2)

        model.showsLevelSheet = false
        await model.levelSheetClosed()
        #expect(try await backend.practiceLevel() == .a2)

        let nextVisit = PracticeHomeModel(repository: backend, answers: answers)
        await nextVisit.load()
        #expect(!nextVisit.showsLevelSheet)
    }

    @Test func aHigherLevelOpensTopics() async {
        let (backend, answers) = makeServices()
        let model = PracticeHomeModel(repository: backend, answers: answers)
        await model.load()
        #expect(!model.isOpen(.caseGenitive))
        #expect(await model.saveLevel(.b1))
        #expect(model.isOpen(.caseGenitive))
        #expect(model.suggestion?.topic == .caseDative)
        #expect(model.otherTopics.count == 6)
    }

    @Test func offlineShowsAMessageAndKeepsLoadedContent() async {
        let (backend, answers) = makeServices(offline: true)
        let model = PracticeHomeModel(repository: backend, answers: answers)
        await model.load()
        #expect(model.phase == .failed)
        #expect(await !model.saveLevel(.b1))

        await backend.setOptions(.init(latency: .zero))
        await model.load()
        #expect(model.phase == .loaded)
        await backend.setOptions(.init(latency: .zero, simulatePracticeOffline: true))
        await model.load()
        #expect(model.phase == .loaded)
        await model.start(.mixed)
        #expect(model.notice == .offline)
        #expect(model.session == nil)
    }

    @Test func anEmptyBankShowsAMessage() async {
        let (backend, answers) = makeServices(noQuestions: true)
        let model = PracticeHomeModel(repository: backend, answers: answers)
        await model.start(.mixed)
        #expect(model.notice == .noQuestions)
        #expect(model.starting == nil)
    }

    @Test func aRoundOpensAndItsScoresShowAfterwards() async throws {
        let (backend, answers) = makeServices()
        let model = PracticeHomeModel(repository: backend, answers: answers)
        await model.load()
        await model.start(.topic(.caseDative))
        let session = try #require(model.session)
        let question = try #require(session.round.current?.question)
        session.choosePreposition(question.preposition)
        // Wait out the pause that guards against double taps.
        try await Task.sleep(for: .milliseconds(500))
        session.chooseDeterminer(question.determiner)
        model.session = nil
        await model.roundClosed()
        #expect(model.stats(for: .caseDative).answered == 1)
    }

    // MARK: Round

    @Test func answersAreSavedAndMissedQuestionsReplayed() async throws {
        let (backend, answers) = makeServices()
        let session = makeSession(backend, answers)
        try answer(session, correctly: false)
        #expect(session.round.current?.chosenText?.hasPrefix("wrong ") == true)
        session.advance()
        try answer(session, correctly: true)
        session.advance()
        await session.waitForSaves()
        #expect(await backend.practiceAnswers.count == 2)
        #expect(session.round.isOver)

        session.practiseMissed()
        #expect(session.round.items.count == 1)
        try answer(session, correctly: true)
        session.advance()
        await session.waitForSaves()
        #expect(await backend.practiceAnswers.last?.isRetry == true)

        await session.loadAnotherRound()
        #expect(!session.round.isOver)
        #expect(!session.round.isRetry)
    }

    @Test func aFailedReportKeepsTheQuestionInTheScore() async throws {
        let (backend, answers) = makeServices(offline: true)
        let session = makeSession(backend, answers)
        try answer(session, correctly: false)
        let question = try #require(session.round.current?.question)
        let report = PracticeReport(questionID: question.id, reason: .unnatural, comment: "")
        #expect(await !session.report(report))
        #expect(session.round.reportedCount == 0)

        await backend.setOptions(.init(latency: .zero))
        #expect(await session.report(report))
        #expect(session.round.reportedCount == 1)
        #expect(session.round.missed.isEmpty)
    }

    @Test func aDoubleTapDoesNotAnswerTheNextStep() throws {
        let (backend, answers) = makeServices()
        let session = PracticeSession(
            questions: Array(MockPracticeData.questions.prefix(1)), choice: .mixed, level: .a1,
            repository: backend, answers: answers, stepPause: .seconds(60)
        )
        let question = try #require(session.round.current?.question)
        session.choosePreposition(question.preposition)
        session.chooseDeterminer(question.determiner)
        #expect(session.round.current?.step == .determiner)
    }

    @Test func examplesOfATopic() {
        let syllabus = PracticeSyllabus.shared
        #expect(syllabus.examples(of: .caseTwoWay, upTo: .a1) == "in, an, auf")
        #expect(syllabus.examples(of: .caseTwoWay, upTo: .b1).hasPrefix("in, an, auf, "))
        #expect(syllabus.examples(of: .caseTwoWay, upTo: .b1).hasSuffix(" …"))
        #expect(syllabus.examples(of: .verbAccusative, upTo: .a2).contains("warten auf"))
        #expect(syllabus.examples(of: .nounPreposition, upTo: .b1) == "Angst vor, Mitleid mit …")
    }
}
