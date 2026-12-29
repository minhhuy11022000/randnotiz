import SwiftUI
import UserNotifications

@main
struct RandnotizApp: App {
    @State private var services: AppServices
    /// `nil` when no Supabase project is configured. The app then runs on mock data without sign-in.
    @State private var auth: AuthModel?
    @State private var reminders: ReminderModel
    @State private var reminderTaps: ReminderTaps
    @AppStorage(AppearanceMode.storageKey) private var appearance: AppearanceMode = .system
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    init() {
        let services: AppServices
        if let config = SupabaseConfig.fromMainBundle() {
            let client = config.makeClient()
            services = .supabase(client: client)
            _auth = State(initialValue: AuthModel(client: client))
        } else {
            services = .mock()
            _auth = State(initialValue: nil)
        }
        _services = State(initialValue: services)
        _reminders = State(initialValue: ReminderModel(profiles: services.profiles))
        // Before launch ends, so a tap that starts the app arrives too.
        let taps = ReminderTaps()
        UNUserNotificationCenter.current().delegate = taps.handler
        _reminderTaps = State(initialValue: taps)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let auth {
                    AuthGate(auth: auth, reminderTaps: reminderTaps.count)
                        .task { await auth.observe() }
                        .onChange(of: auth.state) {
                            if auth.state == .signedOut { Task { await reminders.signedOut() } }
                        }
                        .onOpenURL { url in
                            Task { await auth.handle(url) }
                        }
                } else {
                    RootTabView(reminderTaps: reminderTaps.count)
                }
            }
            .environment(\.services, services)
            .environment(\.auth, auth)
            .environment(\.reminders, reminders)
            .environment(\.locale, language.locale)
            .onAppear { appearance.apply() }
            .onChange(of: appearance) { appearance.apply() }
        }
    }
}

/// Counts tapped reminders. Keeps the notification delegate alive.
@MainActor
@Observable
private final class ReminderTaps {
    private(set) var count = 0
    @ObservationIgnored private(set) var handler: ReminderTapHandler?

    init() {
        handler = ReminderTapHandler { [weak self] in self?.count += 1 }
    }
}

/// Shows sign-in until there is a session, then the privacy notice until it is
/// accepted, then the app. The mock build has no account, so it skips both.
private struct AuthGate: View {
    let auth: AuthModel
    let reminderTaps: Int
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
                RootTabView(reminderTaps: reminderTaps)
            }
            .id(userID)
        }
    }

    private func signOut() {
        Task { await auth.signOut() }
    }
}
