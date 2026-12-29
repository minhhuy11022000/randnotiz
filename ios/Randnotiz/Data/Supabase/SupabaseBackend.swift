import Foundation
import OSLog
import Supabase

/// Entries, error events, the profile and practice from Supabase, for the signed-in user.
/// Row level security limits every query to the user's own rows, so no
/// `user_id` filter is needed when reading.
struct SupabaseBackend: EntryRepository, ErrorEventRepository, ProfileRepository, PracticeRepository {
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

    func fetchEntryDays() async throws -> [Date] {
        try await run("fetchEntryDays") {
            // Supabase returns at most 1000 rows, so a streak is counted up to 1000 days.
            let rows: [EntryDayRow] = try await client.from("entries")
                .select("entry_date")
                .order("entry_date", ascending: false)
                .limit(1000)
                .execute()
                .value
            return rows.compactMap { PostgresDates.day(from: $0.entryDate, calendar: calendar) }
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

    func reminderTime() async throws -> ReminderTime? {
        try await run("reminderTime") {
            let userID = try await client.auth.session.user.id
            let rows: [ProfileReminderRow] = try await client.from("profiles")
                .select("reminder_time")
                .eq("user_id", value: userID)
                .limit(1)
                .execute()
                .value
            return rows.first?.reminderTime.flatMap(ReminderTime.init(string:))
        }
    }

    func setReminderTime(_ time: ReminderTime?) async throws {
        try await run("setReminderTime") {
            let row = ProfileReminderUpsert(userID: try await client.auth.session.user.id, reminderTime: time?.string)
            try await client.from("profiles")
                .upsert(row, onConflict: "user_id")
                .execute()
        }
    }

    // MARK: PracticeRepository

    func practiceLevel() async throws -> PracticeLevel? {
        try await run("practiceLevel") {
            let userID = try await client.auth.session.user.id
            let rows: [ProfilePracticeLevelRow] = try await client.from("profiles")
                .select("practice_level")
                .eq("user_id", value: userID)
                .limit(1)
                .execute()
                .value
            return rows.first?.practiceLevel
        }
    }

    func setPracticeLevel(_ level: PracticeLevel) async throws {
        try await run("setPracticeLevel") {
            let row = ProfilePracticeLevelUpsert(userID: try await client.auth.session.user.id, practiceLevel: level)
            try await client.from("profiles")
                .upsert(row, onConflict: "user_id")
                .execute()
        }
    }

    func practiceOverview() async throws -> [PracticeTopicStats] {
        try await run("practiceOverview") {
            let rows: [PracticeOverviewRow] = try await client.rpc("get_practice_overview")
                .execute()
                .value
            return try rows.compactMap { try $0.stats() }
        }
    }

    func loadRound(_ choice: PracticeChoice, level: PracticeLevel) async throws -> [PracticeQuestion] {
        try await run("loadRound") {
            try await client.rpc("get_practice_round", params: PracticeRoundRequest(topic: choice.serverID, level: level))
                .execute()
                .value
        }
    }

    func practiceResults(since date: Date) async throws -> [PracticeResult] {
        try await run("practiceResults") {
            let reported = try await reportedQuestionIDs()
            // At most 1000 rows per request, as in `fetchEvents`.
            let pageSize = 1000
            var rows: [PracticeResultRow] = []
            while true {
                let page: [PracticeResultRow] = try await client.from("practice_answers")
                    .select(PracticeResultRow.columns)
                    .gte("answered_at", value: PostgresDates.timestampString(from: date))
                    .order("answered_at", ascending: true)
                    .order("id", ascending: true)
                    .range(from: rows.count, to: rows.count + pageSize - 1)
                    .execute()
                    .value
                rows += page
                if page.count < pageSize { break }
            }
            return try rows.filter { !reported.contains($0.questionID) }.compactMap { try $0.result() }
        }
    }

    func practiceQuestions(ids: [UUID]) async throws -> [PracticeQuestion] {
        guard !ids.isEmpty else { return [] }
        return try await run("practiceQuestions") {
            try await client.from("practice_questions")
                .select()
                .in("id", values: ids)
                .execute()
                .value
        }
    }

    func saveAnswers(_ answers: [PracticeAnswer]) async throws {
        guard !answers.isEmpty else { return }
        try await run("saveAnswers") {
            let userID = try await client.auth.session.user.id
            // Answers cannot be changed later: one that already arrived is left alone.
            try await client.from("practice_answers")
                .upsert(
                    answers.map { PracticeAnswerInsert(userID: userID, answer: $0) },
                    onConflict: "id",
                    ignoreDuplicates: true
                )
                .execute()
        }
    }

    func report(_ report: PracticeReport) async throws {
        try await run("report") {
            let row = PracticeReportInsert(userID: try await client.auth.session.user.id, report: report)
            do {
                try await client.from("practice_question_reports").insert(row).execute()
            } catch let error as PostgrestError where error.code == "23505" {
                // Already reported and still open. For the learner that is a sent report.
            }
        }
    }

    // MARK: Private

    /// Questions the user reported, unless the report was settled by fixing them.
    private func reportedQuestionIDs() async throws -> Set<UUID> {
        let rows: [PracticeReportedQuestionRow] = try await client.from("practice_question_reports")
            .select("question_id")
            .neq("status", value: "fixed")
            .execute()
            .value
        return Set(rows.map(\.questionID))
    }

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
