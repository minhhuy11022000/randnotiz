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
    /// Number of distinct entries the rule appeared in.
    let entryCount: Int
    let lastSeen: Date
}

/// Turns raw error events into trend and recurring-error data (plan section 6).
enum TrendService {
    /// A rule is recurring when it appears in at least this many entries in the window.
    static let recurringEntryThreshold = 3
    static let recurringWindowDays = 30

    static func weeklyCounts(
        events: [ErrorEvent],
        includeVoicePunctuation: Bool,
        calendar: Calendar = .current
    ) -> [WeeklyCategoryCount] {
        var buckets: [ErrorCategory: [Date: Int]] = [:]
        for event in filtered(events, includeVoicePunctuation: includeVoicePunctuation) {
            guard let week = calendar.dateInterval(of: .weekOfYear, for: event.createdAt)?.start else { continue }
            buckets[event.category, default: [:]][week, default: 0] += 1
        }
        return buckets
            .flatMap { category, weeks in
                weeks.map { WeeklyCategoryCount(category: category, weekStart: $0.key, count: $0.value) }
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

    static func recurringErrors(
        events: [ErrorEvent],
        includeVoicePunctuation: Bool,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [RecurringError] {
        guard let windowStart = calendar.date(byAdding: .day, value: -recurringWindowDays, to: now) else { return [] }
        let recent = filtered(events, includeVoicePunctuation: includeVoicePunctuation)
            .filter { $0.createdAt >= windowStart && $0.createdAt <= now }

        return Dictionary(grouping: recent, by: \.ruleID)
            .compactMap { ruleID, events -> RecurringError? in
                let entryCount = Set(events.map(\.entryID)).count
                guard entryCount >= recurringEntryThreshold,
                      let latest = events.max(by: { $0.createdAt < $1.createdAt })
                else { return nil }
                return RecurringError(category: latest.category, ruleID: ruleID, entryCount: entryCount, lastSeen: latest.createdAt)
            }
            .sorted { $0.entryCount != $1.entryCount ? $0.entryCount > $1.entryCount : $0.lastSeen > $1.lastSeen }
    }

    private static func filtered(_ events: [ErrorEvent], includeVoicePunctuation: Bool) -> [ErrorEvent] {
        includeVoicePunctuation ? events : events.filter { !$0.possibleSTTArtifact }
    }
}
