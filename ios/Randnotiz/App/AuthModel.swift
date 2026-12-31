import Foundation
import Observation
import OSLog
import Supabase
import SwiftUI

/// Sign-in state for the Supabase build (plan section 4.3). Magic link only for now.
/// The SDK keeps the session in the Keychain; nothing is written to UserDefaults.
@MainActor
@Observable
final class AuthModel {
    enum State: Equatable {
        /// Waiting for the first session event at launch.
        case loading
        case signedOut
        case signedIn(userID: UUID, email: String?)
    }

    private(set) var state: State = .loading
    /// Set when opening a magic link fails, for example because it expired.
    var linkError: String?

    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    var email: String? {
        if case .signedIn(_, let email) = state { return email }
        return nil
    }

    /// Follows the SDK's session events for as long as the calling task lives.
    func observe() async {
        for await (_, session) in client.auth.authStateChanges {
            state = session.map { .signedIn(userID: $0.user.id, email: $0.user.email) } ?? .signedOut
            if session == nil {
                await PendingAnswerStore.standard.clear()
                await SentenceStore.standard.clear()
            }
        }
    }

    func sendMagicLink(to email: String) async throws {
        do {
            try await client.auth.signInWithOTP(
                email: email,
                redirectTo: SupabaseConfig.redirectURL,
                shouldCreateUser: true
            )
        } catch {
            Logger.supabase.error("Sending magic link failed: \(Self.describe(error), privacy: .public)")
            throw error
        }
    }

    /// Finishes sign-in when the magic link opens the app.
    func handle(_ url: URL) async {
        guard url.scheme == SupabaseConfig.redirectURL.scheme else { return }
        do {
            _ = try await client.auth.session(from: url)
            linkError = nil
        } catch {
            Logger.supabase.error("Magic link failed: \(Self.describe(error), privacy: .public)")
            // English key; the view looks it up in the interface language.
            linkError = "This link has expired or was already used. Send a new one."
        }
    }

    func signOut() async {
        do {
            try await client.auth.signOut()
        } catch {
            // The SDK clears the local session even when the server call fails.
            Logger.supabase.error("Sign out failed: \(String(reflecting: type(of: error)), privacy: .public)")
        }
    }

    /// Deletes the account and everything stored with it on the server (`delete_account()`),
    /// then clears this device and signs out. Throws when the server didn't confirm it.
    func deleteAccount() async throws {
        do {
            try await client.rpc("delete_account").execute()
        } catch {
            Logger.supabase.error("Deleting the account failed: \(String(reflecting: type(of: error)), privacy: .public)")
            throw error
        }
        DraftStore().clear()
        // Ends in `.signedOut`, where `observe()` also clears waiting practice answers.
        await signOut()
    }

    /// Error code and server message for the log. Auth errors carry no entry text,
    /// and the email address is not part of these messages.
    nonisolated static func describe(_ error: any Error) -> String {
        if let authError = error as? AuthError {
            return "\(authError.errorCode.rawValue): \(authError.message)"
        }
        return String(reflecting: type(of: error))
    }

    /// A light check that catches typos before a round trip. The server has the final say.
    nonisolated static func looksLikeEmail(_ text: String) -> Bool {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[0].contains(" ") else { return false }
        let domain = parts[1]
        guard let dot = domain.lastIndex(of: "."), !domain.contains(" ") else { return false }
        return dot != domain.startIndex && domain.index(after: dot) != domain.endIndex
    }
}

extension EnvironmentValues {
    /// `nil` when the app runs on mock data.
    @Entry var auth: AuthModel? = nil
}
