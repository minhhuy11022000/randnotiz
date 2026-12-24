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
    /// Starts and closes rounds as the Practice tab does.
    let home: PracticeHomeModel

    private let repository: any PracticeRepository

    init(repository: any PracticeRepository, answers: PracticeAnswerSync) {
        self.repository = repository
        home = PracticeHomeModel(repository: repository, answers: answers)
    }

    var weeks: [WeeklyAccuracy] { PracticeTrends.weeklyAccuracy(results) }
    var missedPairs: [MissedPair] { PracticeTrends.missedPairs(results) }

    func load() async {
        // Also sends answers that waited for a connection.
        await home.load()
        await loadResults()
    }

    func roundClosed() async {
        await home.roundClosed()
        await loadResults()
    }

    /// Results from an earlier visit stay on screen while they refresh.
    private func loadResults() async {
        if phase == .failed { phase = .loading }
        do {
            results = try await repository.practiceResults(since: TrendService.windowStart(weeks: TrendService.weeksShown))
            phase = .loaded
        } catch {
            if Task.isCancelled { return }
            if phase != .loaded { phase = .failed }
        }
    }
}
