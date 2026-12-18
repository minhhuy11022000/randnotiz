import SwiftUI

@main
struct RandnotizApp: App {
    @State private var services: AppServices
    /// `nil` when no Supabase project is configured. The app then runs on mock data without sign-in.
    @State private var auth: AuthModel?
    @AppStorage(AppearanceMode.storageKey) private var appearance: AppearanceMode = .system
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    init() {
        if let config = SupabaseConfig.fromMainBundle() {
            let client = config.makeClient()
            _services = State(initialValue: .supabase(client: client))
            _auth = State(initialValue: AuthModel(client: client))
        } else {
            _services = State(initialValue: .mock())
            _auth = State(initialValue: nil)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let auth {
                    AuthGate(auth: auth)
                        .task { await auth.observe() }
                        .onOpenURL { url in
                            Task { await auth.handle(url) }
                        }
                } else {
                    RootTabView()
                }
            }
            .environment(\.services, services)
            .environment(\.auth, auth)
            .environment(\.locale, language.locale)
            .onAppear { appearance.apply() }
            .onChange(of: appearance) { appearance.apply() }
        }
    }
}

/// Shows sign-in until there is a session, then the privacy notice until it is
/// accepted, then the app. The mock build has no account, so it skips both.
private struct AuthGate: View {
    let auth: AuthModel
    @Environment(\.services) private var services

    var body: some View {
        switch auth.state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.Colors.background)
        case .signedOut:
            SignInView(auth: auth)
        case .signedIn(let userID, _):
            PrivacyGate(profiles: services.profiles, onSignOut: signOut) {
                RootTabView()
            }
            .id(userID)
        }
    }

    private func signOut() {
        Task { await auth.signOut() }
    }
}
