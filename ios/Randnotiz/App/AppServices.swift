import Supabase
import SwiftUI

/// The data sources the features use. Views get these from the environment,
/// so the mock backend can be swapped for Supabase without touching features.
struct AppServices: Sendable {
    let entries: any EntryRepository
    let errorEvents: any ErrorEventRepository
    let corrections: any CorrectionService
    let profiles: any ProfileRepository
    /// Set only when running on mock data, for the developer switches in Settings.
    let mockBackend: MockBackend?

    /// Entries and error events from Supabase. Corrections stay on the mock corrector
    /// until the `correct-entry` Edge Function exists (plan section 5.3), so they are
    /// kept in memory only and are lost when the app restarts.
    static func supabase(client: SupabaseClient) -> AppServices {
        let backend = SupabaseBackend(client: client)
        let corrector = MockBackend(seeded: false)
        return AppServices(entries: backend, errorEvents: backend, corrections: corrector, profiles: backend, mockBackend: nil)
    }

    /// In-memory mock data. Used when no Supabase project is configured, and in previews and tests.
    static func mock(options: MockBackend.Options = .init(), seeded: Bool = true) -> AppServices {
        let backend = MockBackend(options: options, seeded: seeded)
        return AppServices(entries: backend, errorEvents: backend, corrections: backend, profiles: backend, mockBackend: backend)
    }

    /// Fast, seeded mock for SwiftUI previews.
    static let preview = mock(options: .init(latency: .milliseconds(150)))
}

extension EnvironmentValues {
    @Entry var services: AppServices = .preview
}
