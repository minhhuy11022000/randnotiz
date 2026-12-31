import Foundation
import Observation

/// One visit to the full-screen practice: a round, its result, and any rounds started from there.
@MainActor
@Observable
final class PracticeSession: Identifiable {
    let id = UUID()
    private(set) var round: PracticeRound
    /// Some answers of this visit are still only on the device.
    private(set) var hasUnsentAnswers = false
    private(set) var isLoadingRound = false
    /// At least one question was answered in this visit.
    private(set) var hasAnswered = false
    var notice: PracticeNotice?

    private let level: PracticeLevel
    private let repository: any PracticeRepository
    private let answers: PracticeAnswerSync
    private let stepPause: Duration
    /// The next step's buttons appear where the last ones were, so a double tap would answer twice.
    private var isPausing = false
    private var saves: [Task<Void, Never>] = []

    init(
        questions: [PracticeQuestion],
        choice: PracticeChoice,
        level: PracticeLevel,
        repository: any PracticeRepository,
        answers: PracticeAnswerSync,
        stepPause: Duration = .milliseconds(300)
    ) {
        round = PracticeRound(questions: questions, choice: choice)
        self.level = level
        self.repository = repository
        self.answers = answers
        self.stepPause = stepPause
    }

    // MARK: Playing

    func choosePreposition(_ choice: String) {
        guard !isPausing else { return }
        round.choosePreposition(choice)
        pause()
    }

    func chooseDeterminer(_ choice: String) {
        guard !isPausing, let answer = round.chooseDeterminer(choice) else { return }
        hasAnswered = true
        // Not tied to the screen: closing the round must not stop the save.
        saves.append(Task { [answers] in await answers.submit(answer) })
        pause()
    }

    func advance() {
        guard !isPausing else { return }
        round.advance()
        if round.isOver {
            Task { await checkUnsentAnswers() }
        }
        pause()
    }

    /// Returns whether the report arrived. The question then leaves the score.
    func report(_ report: PracticeReport) async -> Bool {
        do {
            try await repository.report(report)
        } catch {
            return false
        }
        if round.current?.question.id == report.questionID { round.markCurrentReported() }
        return true
    }

    // MARK: After the round

    func practiseMissed() {
        guard let retry = round.retryRound() else { return }
        begin(retry)
    }

    /// A new round on the same topic.
    func loadAnotherRound() async {
        guard !isLoadingRound else { return }
        isLoadingRound = true
        defer { isLoadingRound = false }
        // The server picks by past answers, so they have to arrive first.
        await waitForSaves()
        do {
            let questions = try await repository.loadRound(round.choice, level: level)
            guard !questions.isEmpty else {
                notice = .noQuestions
                return
            }
            begin(PracticeRound(questions: questions, choice: round.choice))
        } catch {
            if !Task.isCancelled { notice = .offline }
        }
    }

    func waitForSaves() async {
        for save in saves { await save.value }
        saves = []
    }

    // MARK: Private

    private func begin(_ newRound: PracticeRound) {
        round = newRound
        hasUnsentAnswers = false
        pause()
    }

    private func checkUnsentAnswers() async {
        let finished = round.id
        await waitForSaves()
        let unsent = await answers.hasPending
        if round.id == finished { hasUnsentAnswers = unsent }
    }

    private func pause() {
        guard stepPause > .zero else { return }
        isPausing = true
        Task {
            try? await Task.sleep(for: stepPause)
            isPausing = false
        }
    }
}
