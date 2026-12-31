import Supabase
import SwiftUI

/// The data sources the features use. Views get these from the environment,
/// so the mock backend can be swapped for Supabase without touching features.
struct AppServices: Sendable {
    let entries: any EntryRepository
    let errorEvents: any ErrorEventRepository
    let corrections: any CorrectionService
    let profiles: any ProfileRepository
    let practice: any PracticeRepository
    /// Saves practice answers, also after a lost connection.
    let practiceAnswers: PracticeAnswerSync
    /// Set only when running on mock data, for the developer switches in Settings.
    let mockBackend: MockBackend?

    /// Entries, error events and corrections from Supabase. Corrections come from
    /// the `correct-entry` Edge Function, which also writes the error events.
    static func supabase(client: SupabaseClient) -> AppServices {
        let backend = SupabaseBackend(client: client)
        return AppServices(
            entries: backend,
            errorEvents: backend,
            corrections: SupabaseCorrectionService(client: client),
            profiles: backend,
            practice: backend,
            practiceAnswers: PracticeAnswerSync(repository: backend, store: .standard),
            mockBackend: nil
        )
    }

    /// In-memory mock data. Used when no Supabase project is configured, and in previews and tests.
    static func mock(options: MockBackend.Options = .init(), seeded: Bool = true) -> AppServices {
        let backend = MockBackend(options: options, seeded: seeded)
        // Its own file for every mock, so previews and tests don't share answers.
        let pending = PendingAnswerStore(
            file: URL.temporaryDirectory.appending(path: "practice-mock-\(UUID().uuidString).json")
        )
        return AppServices(
            entries: backend,
            errorEvents: backend,
            corrections: backend,
            profiles: backend,
            practice: backend,
            practiceAnswers: PracticeAnswerSync(repository: backend, store: pending),
            mockBackend: backend
        )
    }

    /// Fast, seeded mock for SwiftUI previews.
    static let preview = mock(options: .init(latency: .milliseconds(150)))
}

extension EnvironmentValues {
    @Entry var services: AppServices = .preview
    /// `nil` in previews.
    @Entry var writingReminder: ReminderModel? = nil
    /// `nil` in previews.
    @Entry var practiceReminder: ReminderModel? = nil
}
