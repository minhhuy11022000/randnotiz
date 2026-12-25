import Foundation

/// Client side of the `correct-entry` Edge Function (plan section 5.3).
/// The server validates and retries; the client validates again before showing anything.
protocol CorrectionService: Sendable {
    /// Asks for a correction of a saved entry. Never throws: any failure becomes `.unavailable`,
    /// because the entry itself is already saved.
    func requestCorrection(for entry: Entry) async -> CorrectionOutcome

    /// The correction stored for an entry, or `nil` if it was never requested.
    func storedCorrection(for entryID: UUID) async -> CorrectionOutcome?
}

extension CorrectionService {
    /// What to show for a saved entry. With `reuseStored`, asks for a new correction only if
    /// none is stored for the current text. Once the day's corrections are used, falls back to
    /// the stored one, which can be for the text before an edit (`CorrectionResult.isOutdated(for:)`).
    func correction(for entry: Entry, reuseStored: Bool) async -> CorrectionOutcome {
        if reuseStored, let stored = await storedCorrection(for: entry.id) {
            guard case .corrected(let result) = stored, result.isOutdated(for: entry) else { return stored }
        }
        let outcome = await requestCorrection(for: entry)
        guard outcome == .limitReached else { return outcome }
        return await storedCorrection(for: entry.id) ?? .limitReached
    }
}
