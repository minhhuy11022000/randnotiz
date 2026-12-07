import SwiftUI

/// The data sources the features use. Views get these from the environment,
/// so the mock backend can be swapped for Supabase without touching features.
struct AppServices: Sendable {
    let entries: any EntryRepository
    let errorEvents: any ErrorEventRepository
    let corrections: any CorrectionService
    /// Set only when running on mock data, for the developer switches in Settings.
    let mockBackend: MockBackend?

    /// Mock data for every build configuration until the Supabase client lands in Phase 1.
    static func mock(options: MockBackend.Options = .init(), seeded: Bool = true) -> AppServices {
        let backend = MockBackend(options: options, seeded: seeded)
        return AppServices(entries: backend, errorEvents: backend, corrections: backend, mockBackend: backend)
    }

    /// Fast, seeded mock for SwiftUI previews.
    static let preview = mock(options: .init(latency: .milliseconds(150)))
}

extension EnvironmentValues {
    @Entry var services: AppServices = .preview
}
