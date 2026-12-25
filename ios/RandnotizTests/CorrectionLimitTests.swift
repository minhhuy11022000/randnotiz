import Foundation
import Testing
@testable import Randnotiz

/// Two corrections per person per day. The server enforces it; the mock behaves the same.
struct CorrectionLimitTests {
    private let backend = MockBackend(options: .init(latency: .zero), seeded: false)

    /// Saves `text` and returns what the correction screen then shows.
    private func saveAndCorrect(_ text: String, reuseStored: Bool = false) async throws -> (Entry, CorrectionResult) {
        let entry = try await backend.save(text: text, inputMethod: .typed)
        guard case .corrected(let result) = await backend.correction(for: entry, reuseStored: reuseStored) else {
            throw RandnotizError.notFound
        }
        return (entry, result)
    }

    @Test func anEditGetsTheSecondCorrectionAlsoWhenOpenedLater() async throws {
        let (first, original) = try await saveAndCorrect("Heute ich bin froh.")
        #expect(!original.isOutdated(for: first))

        // "See corrections" must not stop at the stored correction of the earlier text.
        let (edited, second) = try await saveAndCorrect("Heute ich bin sehr froh.", reuseStored: true)
        #expect(second.correctedText == "Heute bin ich sehr froh.")
        #expect(!second.isOutdated(for: edited))
    }

    @Test func anEditAfterBothCorrectionsKeepsTheLastOneAndItsSource() async throws {
        _ = try await saveAndCorrect("Heute ich bin müde.")
        _ = try await saveAndCorrect("Heute ich bin froh.")
        let (edited, kept) = try await saveAndCorrect("Heute ich bin sehr froh.")
        #expect(kept.correctedText == "Heute bin ich froh.")
        #expect(kept.sourceText == "Heute ich bin froh.")
        #expect(kept.isOutdated(for: edited))
        #expect(try await backend.fetchEvents(since: .distantPast).count == 1)
    }

    @Test func savingTheSameTextAgainCostsNothing() async throws {
        _ = try await saveAndCorrect("Heute ich bin froh.")
        let (again, result) = try await saveAndCorrect("Heute ich bin froh.")
        #expect(!result.isOutdated(for: again))
        // The second correction is still there.
        let (_, second) = try await saveAndCorrect("Heute ich bin sehr froh.")
        #expect(second.correctedText == "Heute bin ich sehr froh.")
    }

    @Test func aFailedCorrectionDoesNotUseUpTheTurn() async throws {
        await backend.setOptions(.init(latency: .zero, simulateCorrectionUnavailable: true))
        let entry = try await backend.save(text: "Heute ich bin froh.", inputMethod: .typed)
        #expect(await backend.correction(for: entry, reuseStored: false) == .unavailable)

        await backend.setOptions(.init(latency: .zero))
        guard case .corrected = await backend.correction(for: entry, reuseStored: true) else {
            Issue.record("Expected a correction on the second try")
            return
        }
    }

    @Test func withoutAStoredCorrectionTheLimitIsShown() async {
        let entry = Entry(
            id: UUID(), userID: UUID(), originalText: "Hallo", correctedText: nil, inputMethod: .typed,
            sttEngine: nil, sttVersion: nil, entryDate: .now, createdAt: .now, updatedAt: .now
        )
        #expect(await UsedUpService().correction(for: entry, reuseStored: true) == .limitReached)
    }
}

private struct UsedUpService: CorrectionService {
    func requestCorrection(for entry: Entry) async -> CorrectionOutcome { .limitReached }
    func storedCorrection(for entryID: UUID) async -> CorrectionOutcome? { nil }
}
