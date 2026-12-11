import Foundation
import OSLog
import Supabase

/// Supabase project settings, read from Info.plist, which takes them from
/// `ios/Config/*.xcconfig` and the untracked `*.local.xcconfig` files.
/// Only the anon key belongs here. The service role key must never reach the app.
struct SupabaseConfig: Equatable, Sendable {
    let url: URL
    let anonKey: String

    /// Where the magic link sends the user back to. Must be listed under
    /// Authentication → URL Configuration → Redirect URLs in Supabase.
    static let redirectURL = URL(string: "randnotiz://auth-callback")!

    /// `nil` when the values are missing or malformed. The app then runs on mock data.
    init?(info: [String: Any]) {
        let rawURL = (info["SUPABASE_URL"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        let key = (info["SUPABASE_ANON_KEY"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        guard !rawURL.isEmpty, !key.isEmpty else { return nil }
        // "//" starts a comment in xcconfig files, so "https://x.supabase.co" arrives as "https:".
        guard let url = URL(string: rawURL), url.scheme == "https", url.host() != nil else {
            Logger.supabase.error("SUPABASE_URL is malformed. In xcconfig files write https:/$()/your-project.supabase.co")
            return nil
        }
        self.url = url
        self.anonKey = key
    }

    static func fromMainBundle() -> SupabaseConfig? {
        SupabaseConfig(info: Bundle.main.infoDictionary ?? [:])
    }

    func makeClient() -> SupabaseClient {
        SupabaseClient(
            supabaseURL: url,
            supabaseKey: anonKey,
            options: SupabaseClientOptions(
                auth: .init(
                    redirectToURL: Self.redirectURL,
                    // Show the stored session at launch without waiting for a refresh.
                    // If the refresh later fails, the SDK emits signedOut.
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }
}

extension Logger {
    static let supabase = Logger(subsystem: "dev.dylandang.randnotiz", category: "supabase")
}
