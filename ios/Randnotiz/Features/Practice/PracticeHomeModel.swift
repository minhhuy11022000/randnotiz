import Foundation
import Observation

/// Why a round could not start.
enum PracticeNotice: Equatable {
    case offline
    case noQuestions
}

/// State of the Practice home screen.
@MainActor
@Observable
final class PracticeHomeModel {
    enum Phase: Equatable {
        case loading, loaded, failed
    }

    /// Used until the learner picks one.
    static let defaultLevel: PracticeLevel = .a2

    private(set) var phase: Phase = .loading
    private(set) var level = PracticeHomeModel.defaultLevel
    private(set) var stats: [PracticeTopicStats] = []
    /// The topic whose questions are loading.
    private(set) var starting: PracticeChoice?
    var showsLevelSheet = false
    var notice: PracticeNotice?
    /// The open round, shown full screen.
    var session: PracticeSession?

    private let repository: any PracticeRepository
    private let answers: PracticeAnswerSync
    private let syllabus: PracticeSyllabus
    private var needsLevel = false
    private var lastSession: PracticeSession?
    private(set) var lastChoice: PracticeChoice?

    init(repository: any PracticeRepository, answers: PracticeAnswerSync, syllabus: PracticeSyllabus = .shared) {
        self.repository = repository
        self.answers = answers
        self.syllabus = syllabus
    }

    // MARK: Content

    var suggestion: TopicSuggestion? {
        TopicSuggestion.suggest(from: stats, level: level, syllabus: syllabus)
    }

    /// Every topic except the suggested one, which has its own card.
    var otherTopics: [PracticeTopic] {
        PracticeTopic.allCases.filter { $0 != suggestion?.topic }
    }

    func isOpen(_ topic: PracticeTopic) -> Bool { syllabus.firstLevel(of: topic) <= level }

    func stats(for topic: PracticeTopic) -> PracticeTopicStats {
        stats.first { $0.topic == topic } ?? PracticeTopicStats(topic: topic)
    }

    // MARK: Loading

    /// Content from an earlier visit stays on screen while it refreshes.
    func load() async {
        if phase == .failed { phase = .loading }
        do {
            // Answers that waited for a connection should count in the scores.
            if await answers.hasPending { await answers.sendPending() }
            async let storedLevel = repository.practiceLevel()
            async let overview = repository.practiceOverview()
            let (loadedLevel, loadedStats) = try await (storedLevel, overview)
            stats = loadedStats
            if let loadedLevel {
                level = loadedLevel
            } else if phase != .loaded {
                needsLevel = true
                showsLevelSheet = true
            }
            phase = .loaded
        } catch {
            // Left the tab while loading: the next visit loads again.
            if Task.isCancelled { return }
            if phase != .loaded { phase = .failed }
        }
    }

    // MARK: Level

    /// Returns whether the level was saved.
    func saveLevel(_ newLevel: PracticeLevel) async -> Bool {
        do {
            try await repository.setPracticeLevel(newLevel)
        } catch {
            return false
        }
        level = newLevel
        needsLevel = false
        return true
    }

    /// Closing the first sheet without a choice means the default level, so the
    /// sheet does not come back on every visit.
    func levelSheetClosed() async {
        guard needsLevel else { return }
        _ = await saveLevel(Self.defaultLevel)
    }

    // MARK: Rounds

    func start(_ choice: PracticeChoice) async {
        guard starting == nil, session == nil else { return }
        starting = choice
        lastChoice = choice
        defer { starting = nil }
        do {
            let questions = try await repository.loadRound(choice, level: level)
            guard !questions.isEmpty else {
                notice = .noQuestions
                return
            }
            let session = PracticeSession(
                questions: questions,
                choice: choice,
                level: level,
                repository: repository,
                answers: answers
            )
            lastSession = session
            self.session = session
        } catch {
            if !Task.isCancelled { notice = .offline }
        }
    }

    /// Refreshes the scores once the round's answers are saved.
    @discardableResult
    func roundClosed() async -> Bool {
        let hasAnswered = lastSession?.hasAnswered ?? false
        await lastSession?.waitForSaves()
        lastSession = nil
        await load()
        return hasAnswered
    }
}
