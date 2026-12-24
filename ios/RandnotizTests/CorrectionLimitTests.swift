import Foundation
import Testing
@testable import Randnotiz

/// One correction per person per day. The server enforces it; the mock behaves the same.
struct CorrectionLimitTests {
    private let backend = MockBackend(options: .init(latency: .zero), seeded: false)

    @Test func anEditAfterTheCorrectionKeepsItAndItsSource() async throws {
        let first = try await backend.save(text: "Heute ich bin froh.", inputMethod: .typed)
        guard case .corrected(let original) = await backend.correction(for: first, reuseStored: false) else {
            Issue.record("Expected a correction")
            return
        }
        #expect(!original.isOutdated(for: first))

        let edited = try await backend.save(text: "Heute ich bin sehr froh.", inputMethod: .typed)
        guard case .corrected(let kept) = await backend.correction(for: edited, reuseStored: false) else {
            Issue.record("Expected the first correction")
            return
        }
        #expect(kept.correctedText == "Heute bin ich froh.")
        #expect(kept.sourceText == "Heute ich bin froh.")
        #expect(kept.isOutdated(for: edited))
        #expect(try await backend.fetchEvents(since: .distantPast).count == 1)
    }

    @Test func savingTheSameTextAgainIsNotOutdated() async throws {
        let entry = try await backend.save(text: "Heute ich bin froh.", inputMethod: .typed)
        _ = await backend.correction(for: entry, reuseStored: false)
        let again = try await backend.save(text: entry.originalText, inputMethod: .typed)
        guard case .corrected(let result) = await backend.correction(for: again, reuseStored: false) else {
            Issue.record("Expected the first correction")
            return
        }
        #expect(!result.isOutdated(for: again))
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
