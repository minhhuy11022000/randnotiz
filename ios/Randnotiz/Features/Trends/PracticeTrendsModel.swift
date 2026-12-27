import Foundation
import Observation

/// State of the Practice section in Trends. Loads apart from the journal, so either can fail alone.
@MainActor
@Observable
final class PracticeTrendsModel {
    enum Phase: Equatable {
        case loading, loaded, failed
    }

    private(set) var phase: Phase = .loading
    private(set) var results: [PracticeResult] = []

    private let repository: any PracticeRepository
    private let answers: PracticeAnswerSync

    init(repository: any PracticeRepository, answers: PracticeAnswerSync) {
        self.repository = repository
        self.answers = answers
    }

    var weeks: [WeeklyAccuracy] { PracticeTrends.weeklyAccuracy(results) }
    var missedPairs: [MissedPair] { PracticeTrends.missedPairs(results) }

    /// Results from an earlier visit stay on screen while they refresh.
    func load() async {
        if phase == .failed { phase = .loading }
        // Answers that waited for a connection should count too.
        if await answers.hasPending { await answers.sendPending() }
        do {
            results = try await repository.practiceResults(since: TrendService.windowStart(weeks: TrendService.weeksShown))
            phase = .loaded
        } catch {
            if Task.isCancelled { return }
            if phase != .loaded { phase = .failed }
        }
    }
}
