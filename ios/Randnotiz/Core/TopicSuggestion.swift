import Foundation

/// The topic the Practice home screen suggests, and why (spec section 4.1).
struct TopicSuggestion: Hashable, Sendable {
    enum Reason: Hashable, Sendable {
        /// Mistakes in this many journal entries of the last 30 days.
        case journal(entries: Int)
        /// The lowest share of right answers.
        case tricky
        case startingPoint
    }

    /// A topic needs this many answers before its score says anything.
    static let minimumAnswers = 10

    let topic: PracticeTopic
    let reason: Reason

    /// `nil` only when no topic is open.
    static func suggest(
        from stats: [PracticeTopicStats],
        level: PracticeLevel,
        syllabus: PracticeSyllabus = .shared
    ) -> TopicSuggestion? {
        let open = syllabus.openTopics(at: level)
        guard let first = open.first else { return nil }
        let byTopic = Dictionary(stats.map { ($0.topic, $0) }, uniquingKeysWith: { first, _ in first })
        // In the fixed topic order, so a full tie goes to the earlier topic.
        let openStats = open.map { byTopic[$0] ?? PracticeTopicStats(topic: $0) }

        var journal: PracticeTopicStats?
        for candidate in openStats where candidate.journalEntries > 0 {
            guard let best = journal else {
                journal = candidate
                continue
            }
            let isNewer = (candidate.lastJournalMistake ?? .distantPast) > (best.lastJournalMistake ?? .distantPast)
            if candidate.journalEntries > best.journalEntries
                || (candidate.journalEntries == best.journalEntries && isNewer) {
                journal = candidate
            }
        }
        if let journal {
            return TopicSuggestion(topic: journal.topic, reason: .journal(entries: journal.journalEntries))
        }

        func share(_ stats: PracticeTopicStats) -> Double { Double(stats.correct) / Double(stats.answered) }
        // A topic without a single mistake is not "tricky".
        let tricky = openStats
            .filter { $0.answered >= minimumAnswers && $0.correct < $0.answered }
            .min { share($0) < share($1) }
        if let tricky { return TopicSuggestion(topic: tricky.topic, reason: .tricky) }

        let untouched = openStats.first { $0.answered == 0 }?.topic
        return TopicSuggestion(topic: untouched ?? first, reason: .startingPoint)
    }
}
