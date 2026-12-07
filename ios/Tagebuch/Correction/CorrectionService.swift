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
