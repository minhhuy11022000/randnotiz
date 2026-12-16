import SwiftUI

@main
struct RandnotizApp: App {
    @State private var services: AppServices
    /// `nil` when no Supabase project is configured. The app then runs on mock data without sign-in.
    @State private var auth: AuthModel?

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
        }
    }
}

/// Shows sign-in until there is a session, then the app.
private struct AuthGate: View {
    let auth: AuthModel

    var body: some View {
        switch auth.state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.Colors.background)
        case .signedOut:
            SignInView(auth: auth)
        case .signedIn:
            RootTabView()
        }
    }
}
