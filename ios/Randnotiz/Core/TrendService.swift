import Foundation

struct WeeklyCategoryCount: Identifiable, Hashable, Sendable {
    var id: String { "\(category.rawValue)|\(weekStart.timeIntervalSince1970)" }
    let category: ErrorCategory
    let weekStart: Date
    let count: Int
}

struct RecurringError: Identifiable, Hashable, Sendable {
    var id: String { ruleID }
    let category: ErrorCategory
    let ruleID: String
    /// The distinct entries the rule appeared in, newest first. Never empty.
    let occurrences: [Occurrence]

    struct Occurrence: Hashable, Sendable {
        let entryID: UUID
        let date: Date
    }

    var entryCount: Int { occurrences.count }
    var lastSeen: Date { occurrences.first?.date ?? .distantPast }
}

/// Turns raw error events into trend and recurring-error data (plan section 6).
enum TrendService {
    /// A rule is recurring when it appears in at least this many entries in the window.
    static let recurringEntryThreshold = 3
    static let recurringWindowDays = 30
    /// The charts show this many weeks.
    static let weeksShown = 8

    /// The start of the first of `weeks` calendar weeks, the last of which contains `now`.
    /// Starting on a week boundary keeps the first point of the chart a full week.
    static func windowStart(weeks: Int, now: Date = .now, calendar: Calendar = .current) -> Date {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        return calendar.date(byAdding: .weekOfYear, value: 1 - weeks, to: thisWeek) ?? thisWeek
    }

    /// Errors per category and week, oldest week first.
    ///
    /// Every category that appears gets a point for every week with a corrected entry, so a
    /// week without that error counts as 0. Weeks without any corrected entry get no point:
    /// nothing was written, which is not the same as writing without mistakes.
    static func weeklyCounts(
        events: [ErrorEvent],
        correctedEntryDates: [Date],
        includeVoicePunctuation: Bool,
        calendar: Calendar = .current
    ) -> [WeeklyCategoryCount] {
        func week(_ date: Date) -> Date? { calendar.dateInterval(of: .weekOfYear, for: date)?.start }

        var buckets: [ErrorCategory: [Date: Int]] = [:]
        for event in filtered(events, includeVoicePunctuation: includeVoicePunctuation) {
            guard let week = week(event.createdAt) else { continue }
            buckets[event.category, default: [:]][week, default: 0] += 1
        }
        let weeks = Set(correctedEntryDates.compactMap(week)).union(events.compactMap { week($0.createdAt) })
        return buckets
            .flatMap { category, counts in
                weeks.map { WeeklyCategoryCount(category: category, weekStart: $0, count: counts[$0] ?? 0) }
            }
            .sorted { ($0.weekStart, $0.category.rawValue) < ($1.weekStart, $1.category.rawValue) }
    }

    /// Categories ordered by total count, highest first.
    static func topCategories(_ counts: [WeeklyCategoryCount], limit: Int) -> [ErrorCategory] {
        let totals = Dictionary(grouping: counts, by: \.category).mapValues { $0.reduce(0) { $0 + $1.count } }
        return totals
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }
            .prefix(limit)
            .map(\.key)
    }

    /// Rules that appear in at least `recurringEntryThreshold` entries of the last
    /// `recurringWindowDays` days, most frequent first. Catch-all rules are left out.
    static func recurringErrors(
        events: [ErrorEvent],
        includeVoicePunctuation: Bool,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [RecurringError] {
        guard let windowStart = calendar.date(byAdding: .day, value: -recurringWindowDays, to: now) else { return [] }
        let recent = filtered(events, includeVoicePunctuation: includeVoicePunctuation)
            .filter { $0.createdAt >= windowStart && $0.createdAt <= now && !RuleTaxonomy.isCatchAll($0.ruleID) }

        return Dictionary(grouping: recent, by: \.ruleID)
            .compactMap { ruleID, events -> RecurringError? in
                let occurrences = Dictionary(grouping: events, by: \.entryID)
                    .compactMap { entryID, events in
                        events.map(\.createdAt).max().map { RecurringError.Occurrence(entryID: entryID, date: $0) }
                    }
                    .sorted { $0.date > $1.date }
                guard occurrences.count >= recurringEntryThreshold, let category = events.first?.category else { return nil }
                return RecurringError(category: category, ruleID: ruleID, occurrences: occurrences)
            }
            .sorted {
                if $0.entryCount != $1.entryCount { return $0.entryCount > $1.entryCount }
                if $0.lastSeen != $1.lastSeen { return $0.lastSeen > $1.lastSeen }
                return $0.ruleID < $1.ruleID
            }
    }

    private static func filtered(_ events: [ErrorEvent], includeVoicePunctuation: Bool) -> [ErrorEvent] {
        includeVoicePunctuation ? events : events.filter { !$0.possibleSTTArtifact }
    }
}
