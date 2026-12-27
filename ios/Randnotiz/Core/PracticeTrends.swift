import Foundation

/// One saved practice answer with the facts of its question, for the Trends tab.
struct PracticeResult: Identifiable, Hashable, Sendable {
    let id: UUID
    let questionID: UUID
    let topic: PracticeTopic
    let preposition: String
    /// For example "warten auf". `nil` in case topics.
    let verbPhrase: String?
    let chosenPreposition: String
    let chosenDeterminer: String
    /// Both steps were right.
    let isCorrect: Bool
    let isRetry: Bool
    let answeredAt: Date
}

/// A preposition as it is learned: "warten auf" in the verb and noun topics, "mit" in a case topic.
struct PracticePair: Hashable, Sendable {
    let topic: PracticeTopic
    let preposition: String
    let verbPhrase: String?

    var name: String { verbPhrase ?? preposition }
}

struct WeeklyAccuracy: Identifiable, Hashable, Sendable {
    var id: Date { weekStart }
    let weekStart: Date
    let answered: Int
    let correct: Int

    var share: Double { Double(correct) / Double(answered) }
}

struct MissedPair: Identifiable, Hashable, Sendable {
    var id: String { "\(pair.topic.rawValue)|\(pair.name)" }
    let pair: PracticePair
    let missed: Int
    let answered: Int
    /// The latest wrong answer to each missed question, newest first. Never empty.
    let mistakes: [PracticeResult]

    var lastMissed: Date { mistakes.first?.answeredAt ?? .distantPast }
}

/// How one kind of preposition goes in Practice and in the journal.
struct PracticeComparison: Identifiable, Hashable, Sendable {
    var id: String { topics.map(\.rawValue).joined(separator: "|") }
    /// Two topics when the journal cannot tell them apart.
    let topics: [PracticeTopic]
    let answered: Int
    let correct: Int
    /// Corrected entries with such a mistake, and all corrected entries.
    let journalMistakes: Int
    let journalEntries: Int

    var share: Double { Double(correct) / Double(answered) }
    /// Known when asked, but not yet when writing.
    var isOnlyRightInPractice: Bool { share >= PracticeTrends.goodShare && journalMistakes > 0 }
}

/// Turns practice answers into the Practice section of Trends (spec section 4.5).
/// Retries repeat a question whose answer was just shown, so they never count as right or wrong.
enum PracticeTrends {
    /// Missed pairs and the comparison look at this many days.
    static let windowDays = 30
    /// This many right answers in a row take a pair off the list. Retries count here.
    static let rightAnswersToClear = 3
    /// From this share on, a topic counts as known in Practice.
    static let goodShare = 0.8

    /// Topics as the journal can judge them. Its rules do not say which case a verb takes.
    /// Left out: genitive, whose rule also covers possession, and nouns, which have no rule.
    private static let comparedTopics: [[PracticeTopic]] = [
        [.caseDative], [.caseAccusative], [.caseTwoWay], [.verbAccusative, .verbDative],
    ]

    /// The share of right answers per week, oldest first. Weeks without answers are left out.
    static func weeklyAccuracy(_ results: [PracticeResult], calendar: Calendar = .current) -> [WeeklyAccuracy] {
        Dictionary(grouping: results.filter { !$0.isRetry }) {
            calendar.dateInterval(of: .weekOfYear, for: $0.answeredAt)?.start ?? $0.answeredAt
        }
        .map { WeeklyAccuracy(weekStart: $0, answered: $1.count, correct: $1.count(where: \.isCorrect)) }
        .sorted { $0.weekStart < $1.weekStart }
    }

    /// Pairs with a mistake in the last 30 days, most mistakes first.
    static func missedPairs(_ results: [PracticeResult], now: Date = .now) -> [MissedPair] {
        let groups = Dictionary(grouping: recent(results, now: now)) {
            PracticePair(topic: $0.topic, preposition: $0.preposition, verbPhrase: $0.verbPhrase)
        }
        return groups
            .compactMap { pair, results -> MissedPair? in
                let latest = results.sorted { $0.answeredAt > $1.answeredAt }.prefix(rightAnswersToClear)
                if latest.count == rightAnswersToClear, latest.allSatisfy(\.isCorrect) { return nil }
                let counted = results.filter { !$0.isRetry }
                let missed = counted.filter { !$0.isCorrect }
                guard !missed.isEmpty else { return nil }
                let mistakes = Dictionary(grouping: missed, by: \.questionID)
                    .compactMap { $1.max { $0.answeredAt < $1.answeredAt } }
                    .sorted { $0.answeredAt > $1.answeredAt }
                return MissedPair(pair: pair, missed: missed.count, answered: counted.count, mistakes: mistakes)
            }
            .sorted {
                if $0.missed != $1.missed { return $0.missed > $1.missed }
                if $0.answered != $1.answered { return $0.answered < $1.answered }
                if $0.lastMissed != $1.lastMissed { return $0.lastMissed > $1.lastMissed }
                return $0.id < $1.id
            }
    }

    /// Topics with enough answers to compare, those known only in Practice first. Empty
    /// without a corrected journal entry in the last 30 days.
    static func comparisons(
        results: [PracticeResult],
        events: [ErrorEvent],
        correctedEntryDates: [Date],
        syllabus: PracticeSyllabus = .shared,
        now: Date = .now
    ) -> [PracticeComparison] {
        let start = windowStart(now: now)
        let entries = correctedEntryDates.count { $0 >= start }
        guard entries > 0 else { return [] }
        let answers = recent(results, now: now).filter { !$0.isRetry }
        let mistakes = events.filter { $0.createdAt >= start && !$0.possibleSTTArtifact }

        let rows = comparedTopics.compactMap { topics -> PracticeComparison? in
            let answers = answers.filter { topics.contains($0.topic) }
            guard answers.count >= TopicSuggestion.minimumAnswers else { return nil }
            let rules = topics.reduce(into: Set<String>()) { $0.formUnion(syllabus.journalRules(of: $1)) }
            let wrongEntries = Set(mistakes.filter { rules.contains($0.ruleID) }.map(\.entryID)).count
            return PracticeComparison(
                topics: topics,
                answered: answers.count,
                correct: answers.count(where: \.isCorrect),
                journalMistakes: wrongEntries,
                // An entry's day starts before its mistakes, so one may miss the edge of the window.
                journalEntries: max(entries, wrongEntries)
            )
        }
        return rows.filter(\.isOnlyRightInPractice) + rows.filter { !$0.isOnlyRightInPractice }
    }

    private static func windowStart(now: Date) -> Date { now.addingTimeInterval(-Double(windowDays) * 86_400) }

    private static func recent(_ results: [PracticeResult], now: Date) -> [PracticeResult] {
        let start = windowStart(now: now)
        return results.filter { $0.answeredAt >= start }
    }
}
