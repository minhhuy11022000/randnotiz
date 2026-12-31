import SwiftUI
import UserNotifications

@main
struct RandnotizApp: App {
    @State private var services: AppServices
    /// `nil` when no Supabase project is configured. The app then runs on mock data without sign-in.
    @State private var auth: AuthModel?
    @State private var writingReminder: ReminderModel
    @State private var practiceReminder: ReminderModel
    @State private var reminderTaps: ReminderTaps
    @State private var ankiInbox = AnkiInbox()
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
        _writingReminder = State(initialValue: ReminderModel(.writing(services.profiles)))
        _practiceReminder = State(initialValue: ReminderModel(.practice(services.practice)))
        // Before launch ends, so a tap that starts the app arrives too.
        let taps = ReminderTaps()
        UNUserNotificationCenter.current().delegate = taps.handler
        _reminderTaps = State(initialValue: taps)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let auth {
                    AuthGate(auth: auth, reminderTap: reminderTaps.latest)
                        .task { await auth.observe() }
                        .onChange(of: auth.state) {
                            guard auth.state == .signedOut else { return }
                            Task {
                                await writingReminder.signedOut()
                                await practiceReminder.signedOut()
                            }
                        }
                } else {
                    RootTabView(reminderTap: reminderTaps.latest)
                }
            }
            .environment(\.services, services)
            .environment(\.auth, auth)
            .environment(\.writingReminder, writingReminder)
            .environment(\.practiceReminder, practiceReminder)
            .environment(\.ankiInbox, ankiInbox)
            .environment(\.locale, language.locale)
            .onOpenURL { url in
                if url.isFileURL {
                    ankiInbox.file = url
                } else if let auth {
                    Task { await auth.handle(url) }
                }
            }
            .onAppear { appearance.apply() }
            .onChange(of: appearance) { appearance.apply() }
        }
    }
}

/// Remembers the last tapped reminder. Keeps the notification delegate alive.
@MainActor
@Observable
private final class ReminderTaps {
    private(set) var latest: ReminderTap?
    @ObservationIgnored private(set) var handler: ReminderTapHandler?

    init() {
        handler = ReminderTapHandler { [weak self] kind in self?.latest = ReminderTap(kind: kind) }
    }
}

/// Shows sign-in until there is a session, then the privacy notice until it is
/// accepted, then the app. The mock build has no account, so it skips both.
private struct AuthGate: View {
    let auth: AuthModel
    let reminderTap: ReminderTap?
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
                RootTabView(reminderTap: reminderTap)
            }
            .id(userID)
        }
    }

    private func signOut() {
        Task { await auth.signOut() }
    }
}
