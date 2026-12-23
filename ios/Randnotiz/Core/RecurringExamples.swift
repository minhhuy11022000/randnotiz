import Foundation

/// One past correction for a recurring error: the fragment only, never the whole entry (D4).
struct RecurringExample: Identifiable, Hashable, Sendable {
    var id: String { "\(entryID)|\(correction.id)" }
    let entryID: UUID
    let date: Date
    let correction: Correction
}

enum RecurringExamples {
    /// How many entries to look in, newest first.
    static let entryLimit = 5

    /// The corrections for `error`'s rule in its most recent entries, newest first.
    static func load(for error: RecurringError, from corrections: any CorrectionService) async -> [RecurringExample] {
        var examples: [RecurringExample] = []
        for occurrence in error.occurrences.prefix(entryLimit) {
            guard case .corrected(let result) = await corrections.storedCorrection(for: occurrence.entryID) else { continue }
            for correction in result.corrections where correction.ruleID == error.ruleID {
                let example = RecurringExample(entryID: occurrence.entryID, date: occurrence.date, correction: correction)
                // The same fragment twice in one entry is one example.
                if !examples.contains(where: { $0.id == example.id }) { examples.append(example) }
            }
        }
        return examples
    }
}
