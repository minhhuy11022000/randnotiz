import Foundation
import Testing
@testable import Randnotiz

@MainActor
struct TodayViewModelTests {
    private func makeDraftStore() -> DraftStore {
        let suite = "TodayViewModelTests.\(UUID().uuidString)"
        return DraftStore(defaults: UserDefaults(suiteName: suite)!)
    }

    private func fastBackend(_ options: MockBackend.Options = .init(latency: .zero), seeded: Bool = false) -> MockBackend {
        var options = options
        options.latency = .zero
        return MockBackend(options: options, seeded: seeded)
    }

    @Test func startsEmptyWhenNothingSavedToday() async {
        let model = TodayViewModel(entries: fastBackend(), draftStore: makeDraftStore())
        await model.load()
        #expect(model.phase == .editing)
        #expect(model.isEmpty)
        #expect(!model.canSave)
    }

    @Test func seededDataGivesStreakOfSix() async {
        let model = TodayViewModel(entries: fastBackend(seeded: true), draftStore: makeDraftStore())
        await model.load()
        #expect(model.streak == 6)
    }

    @Test func savingMovesToSavedAndClearsDraft() async {
        let drafts = makeDraftStore()
        let model = TodayViewModel(entries: fastBackend(), draftStore: drafts)
        await model.load()

        model.text = "Heute war ein schöner Tag."
        #expect(drafts.load()?.text == "Heute war ein schöner Tag.")
        #expect(model.canSave)

        await model.save()
        guard case .saved(let entry) = model.phase else {
            Issue.record("Expected saved phase, got \(model.phase)")
            return
        }
        #expect(entry.originalText == "Heute war ein schöner Tag.")
        #expect(model.entryToReview == entry)
        #expect(drafts.load() == nil)
        #expect(model.streak == 1)
    }

    @Test func failedSaveKeepsTheText() async {
        var options = MockBackend.Options()
        options.simulateSaveFailure = true
        let drafts = makeDraftStore()
        let model = TodayViewModel(entries: fastBackend(options), draftStore: drafts)
        await model.load()

        model.text = "Bitte nicht verlieren."
        await model.save()

        #expect(model.phase == .editing)
        #expect(model.text == "Bitte nicht verlieren.")
        #expect(model.errorMessage != nil)
        #expect(drafts.load()?.text == "Bitte nicht verlieren.")
    }

    @Test func draftIsRestoredAfterRestart() async {
        let drafts = makeDraftStore()
        drafts.save(.init(text: "Halb geschrieben", inputMethod: .typed))
        let model = TodayViewModel(entries: fastBackend(), draftStore: drafts)
        await model.load()
        #expect(model.text == "Halb geschrieben")
        #expect(model.phase == .editing)
    }

    @Test func editingThenCancelRestoresSavedEntry() async {
        let backend = fastBackend()
        let model = TodayViewModel(entries: backend, draftStore: makeDraftStore())
        await model.load()
        model.text = "Erste Version."
        await model.save()

        model.startEditing()
        model.text = "Zweite Version."
        model.cancelEditing()

        #expect(model.text == "Erste Version.")
        guard case .saved = model.phase else {
            Issue.record("Expected saved phase")
            return
        }
    }

    @Test func streakCountsPastSixtyDays() async throws {
        let calendar = Calendar.current
        let clock = TestClock(try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 1, hour: 12))))
        let backend = MockBackend(options: .init(latency: .zero), seeded: false, now: { clock.now })
        for _ in 0..<75 {
            _ = try await backend.save(text: "Heute war gut.", inputMethod: .typed)
            clock.now = try #require(calendar.date(byAdding: .day, value: 1, to: clock.now))
        }
        let model = TodayViewModel(entries: backend, draftStore: makeDraftStore(), now: { clock.now })
        await model.load()
        #expect(model.streak == 75)
    }

    @Test func newDayStartsANewPage() async throws {
        let calendar = Calendar.current
        let clock = TestClock(try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 1, hour: 22))))
        let backend = MockBackend(options: .init(latency: .zero), seeded: false, now: { clock.now })
        let model = TodayViewModel(entries: backend, draftStore: makeDraftStore(), now: { clock.now })
        await model.load()
        model.text = "Heute war gut."
        await model.save()

        await model.refreshForNewDay()
        #expect(model.text == "Heute war gut.")

        clock.now = try #require(calendar.date(byAdding: .hour, value: 10, to: clock.now))
        await model.refreshForNewDay()
        #expect(model.phase == .editing)
        #expect(model.isEmpty)
        #expect(!model.isEditingSavedEntry)
        #expect(model.streak == 1)
    }

    @Test func newDayKeepsUnsavedText() async throws {
        let calendar = Calendar.current
        let clock = TestClock(try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 1, hour: 22))))
        let backend = MockBackend(options: .init(latency: .zero), seeded: false, now: { clock.now })
        let model = TodayViewModel(entries: backend, draftStore: makeDraftStore(), now: { clock.now })
        await model.load()
        model.text = "Noch nicht fertig"

        clock.now = try #require(calendar.date(byAdding: .day, value: 1, to: clock.now))
        await model.refreshForNewDay()
        #expect(model.text == "Noch nicht fertig")
        #expect(model.canSave)
    }

    @Test func correctionUnavailableStillKeepsEntry() async throws {
        var options = MockBackend.Options()
        options.simulateCorrectionUnavailable = true
        let backend = fastBackend(options)
        let entry = try await backend.save(text: "Ich habe mit meine Freundin gekocht.", inputMethod: .typed)

        let outcome = await backend.requestCorrection(for: entry)
        #expect(outcome == .unavailable)
        let today = try await backend.fetchToday()
        #expect(today?.originalText == "Ich habe mit meine Freundin gekocht.")
    }
}
