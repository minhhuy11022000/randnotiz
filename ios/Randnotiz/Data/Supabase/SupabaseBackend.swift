import Foundation
import OSLog
import Supabase

/// Entries, error events and the profile from Supabase, for the signed-in user.
/// Row level security limits every query to the user's own rows, so no
/// `user_id` filter is needed when reading.
struct SupabaseBackend: EntryRepository, ErrorEventRepository, ProfileRepository {
    let client: SupabaseClient
    var calendar: Calendar = .current
    var now: @Sendable () -> Date = { .now }

    // MARK: EntryRepository

    func fetchToday() async throws -> Entry? {
        try await run("fetchToday") {
            let today = PostgresDates.dayString(from: now(), calendar: calendar)
            let rows: [EntryRow] = try await client.from("entries")
                .select()
                .eq("entry_date", value: today)
                .limit(1)
                .execute()
                .value
            return try rows.first?.entry(calendar: calendar)
        }
    }

    func save(text: String, inputMethod: InputMethod) async throws -> Entry {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw RandnotizError.emptyEntry }
        return try await run("save") {
            let timestamp = now()
            let row = EntryUpsert(
                userID: try await client.auth.session.user.id,
                originalText: text,
                inputMethod: inputMethod,
                sttEngine: inputMethod == .voice ? "apple-speech-on-device" : nil,
                entryDate: PostgresDates.dayString(from: timestamp, calendar: calendar),
                updatedAt: PostgresDates.timestampString(from: timestamp)
            )
            // One entry per day: the unique (user_id, entry_date) constraint turns a
            // second save on the same day into an update of the existing row.
            let saved: EntryRow = try await client.from("entries")
                .upsert(row, onConflict: "user_id,entry_date")
                .select()
                .single()
                .execute()
                .value
            return try saved.entry(calendar: calendar)
        }
    }

    func fetchRecent(limit: Int) async throws -> [Entry] {
        try await run("fetchRecent") {
            let rows: [EntryRow] = try await client.from("entries")
                .select()
                .order("entry_date", ascending: false)
                .limit(limit)
                .execute()
                .value
            return try rows.map { try $0.entry(calendar: calendar) }
        }
    }

    func fetchEntries(in interval: DateInterval) async throws -> [Entry] {
        try await run("fetchEntries") {
            let rows: [EntryRow] = try await client.from("entries")
                .select()
                .gte("entry_date", value: PostgresDates.dayString(from: interval.start, calendar: calendar))
                .lt("entry_date", value: PostgresDates.dayString(from: interval.end, calendar: calendar))
                .order("entry_date", ascending: true)
                .execute()
                .value
            return try rows.map { try $0.entry(calendar: calendar) }
        }
    }

    // MARK: ErrorEventRepository

    func fetchEvents(since date: Date) async throws -> [ErrorEvent] {
        try await run("fetchEvents") {
            // Supabase returns at most 1000 rows per request, and drops the rest silently.
            let pageSize = 1000
            var events: [ErrorEvent] = []
            while true {
                let rows: [ErrorEventRow] = try await client.from("error_events")
                    .select()
                    .gte("created_at", value: PostgresDates.timestampString(from: date))
                    .order("created_at", ascending: true)
                    .order("id", ascending: true)
                    .range(from: events.count, to: events.count + pageSize - 1)
                    .execute()
                    .value
                events += try rows.map { try $0.event() }
                if rows.count < pageSize { return events }
            }
        }
    }

    // MARK: ProfileRepository

    func privacyAcceptedAt() async throws -> Date? {
        try await run("privacyAcceptedAt") {
            let userID = try await client.auth.session.user.id
            let rows: [ProfilePrivacyRow] = try await client.from("profiles")
                .select("privacy_accepted_at")
                .eq("user_id", value: userID)
                .limit(1)
                .execute()
                .value
            return try rows.first?.acceptedAt()
        }
    }

    func acceptPrivacyNotice() async throws {
        try await run("acceptPrivacyNotice") {
            // Upsert rather than update: migration 0002 creates the profile at sign-up,
            // but an account made before that migration ran may still have no row.
            let row = ProfilePrivacyUpsert(
                userID: try await client.auth.session.user.id,
                privacyAcceptedAt: PostgresDates.timestampString(from: now())
            )
            try await client.from("profiles")
                .upsert(row, onConflict: "user_id")
                .execute()
        }
    }

    // MARK: Private

    /// Turns any failure into `RandnotizError.network`, which the screens know how to
    /// show. The error type is logged publicly; the message is private (visible in
    /// Xcode, redacted in device logs). Entry text is never logged.
    private func run<T: Sendable>(_ operation: StaticString, _ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch let error as RandnotizError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            Logger.supabase.error("""
                \(operation, privacy: .public) failed: \
                \(String(reflecting: type(of: error)), privacy: .public) \
                \(error.localizedDescription, privacy: .private)
                """)
            throw RandnotizError.network
        }
    }
}
