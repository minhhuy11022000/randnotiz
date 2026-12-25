import Foundation
import Testing
@testable import Randnotiz

struct PostgresDatesTests {
    private func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    @Test func dayStringUsesTheUsersTimeZoneNotUTC() throws {
        // 2026-12-09 23:30 UTC is already 10 December at 06:30 in Vietnam.
        let instant = try #require(PostgresDates.timestamp(from: "2026-12-09T23:30:00+00:00"))
        #expect(PostgresDates.dayString(from: instant, calendar: calendar("Asia/Ho_Chi_Minh")) == "2026-12-10")
        #expect(PostgresDates.dayString(from: instant, calendar: calendar("Europe/Berlin")) == "2026-12-10")
        #expect(PostgresDates.dayString(from: instant, calendar: calendar("America/New_York")) == "2026-12-09")
    }

    @Test func dayRoundTripsToStartOfDay() throws {
        let cal = calendar("Asia/Ho_Chi_Minh")
        let day = try #require(PostgresDates.day(from: "2026-03-05", calendar: cal))
        #expect(day == cal.startOfDay(for: day))
        #expect(PostgresDates.dayString(from: day, calendar: cal) == "2026-03-05")
    }

    @Test(arguments: ["", "2026-12", "not-a-date", "2026/12/10"])
    func malformedDayIsRejected(_ text: String) {
        #expect(PostgresDates.day(from: text, calendar: .current) == nil)
    }

    @Test(arguments: [
        "2026-12-10T15:50:56.386451+00:00",
        "2026-12-10T15:50:56.386+00:00",
        "2026-12-10T15:50:56+00:00",
        "2026-12-10T22:50:56.386451+07:00",
    ])
    func parsesPostgrestTimestamps(_ text: String) throws {
        let date = try #require(PostgresDates.timestamp(from: text))
        let expected = try #require(PostgresDates.timestamp(from: "2026-12-10T15:50:56Z"))
        #expect(abs(date.timeIntervalSince(expected)) < 1)
    }
}

struct SupabaseRowTests {
    @Test func decodesAnEntriesRow() throws {
        let json = """
        {"id":"7C9E6679-7425-40DE-944B-E07FC1F90AE7","user_id":"9B2D7E4A-1111-4C3B-8E2F-5A6B7C8D9E0F",
         "original_text":"Ich bin müde.","corrected_text":null,"input_method":"typed",
         "stt_engine":null,"stt_version":null,"entry_date":"2026-12-10",
         "created_at":"2026-12-10T15:50:56.386451+00:00","updated_at":"2026-12-10T15:50:56.386451+00:00"}
        """
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let entry = try JSONDecoder().decode(EntryRow.self, from: Data(json.utf8)).entry(calendar: cal)
        #expect(entry.originalText == "Ich bin müde.")
        #expect(entry.inputMethod == .typed)
        #expect(entry.entryDate == cal.date(from: DateComponents(year: 2026, month: 12, day: 10)))
    }

    @Test func upsertLeavesTheCorrectionAlone() throws {
        let row = EntryUpsert(
            userID: UUID(),
            originalText: "Hallo",
            inputMethod: .typed,
            sttEngine: nil,
            entryDate: "2026-12-10",
            updatedAt: "2026-12-10T15:50:56.386Z"
        )
        let object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(row)) as? [String: Any])
        // Corrections are limited per day, so a second save must not clear the stored one.
        #expect(!object.keys.contains("corrected_text"))
        #expect(!object.keys.contains("corrections"))
        #expect(object["entry_date"] as? String == "2026-12-10")
        #expect(object["id"] == nil)
    }

    @Test func unknownCategoryBecomesOther() throws {
        let json = """
        {"id":"7C9E6679-7425-40DE-944B-E07FC1F90AE7","user_id":"9B2D7E4A-1111-4C3B-8E2F-5A6B7C8D9E0F",
         "entry_id":"1B2D7E4A-1111-4C3B-8E2F-5A6B7C8D9E0F","category":"Konjunktiv","rule_id":"konj.ii",
         "entry_error_count":2,"entry_word_count":40,"input_method":"voice","possible_stt_artifact":false,
         "transcript_edit_ratio":0.12,"prompt_version":"v1","created_at":"2026-12-10T15:50:56+00:00"}
        """
        let event = try JSONDecoder().decode(ErrorEventRow.self, from: Data(json.utf8)).event()
        #expect(event.category == .other)
        #expect(event.transcriptEditRatio == 0.12)
    }
}

struct SupabaseConfigTests {
    @Test func readsValidValues() throws {
        let config = try #require(SupabaseConfig(info: [
            "SUPABASE_URL": "https://abcd.supabase.co",
            "SUPABASE_ANON_KEY": "anon",
        ]))
        #expect(config.url.host() == "abcd.supabase.co")
    }

    @Test(arguments: [
        ["SUPABASE_URL": "", "SUPABASE_ANON_KEY": ""],
        // Build settings that were never filled in stay unexpanded or empty.
        ["SUPABASE_URL": "https://abcd.supabase.co", "SUPABASE_ANON_KEY": ""],
        // "https://..." written in an xcconfig loses everything after "//".
        ["SUPABASE_URL": "https:", "SUPABASE_ANON_KEY": "anon"],
        ["SUPABASE_URL": "http://abcd.supabase.co", "SUPABASE_ANON_KEY": "anon"],
    ])
    func missingOrMalformedValuesFallBackToMock(_ info: [String: String]) {
        #expect(SupabaseConfig(info: info) == nil)
    }
}

struct EmailCheckTests {
    @Test(arguments: ["a@b.de", "dylan.dang@example.com", " lerner@mail.co.uk "])
    func acceptsEmails(_ text: String) {
        #expect(AuthModel.looksLikeEmail(text))
    }

    @Test(arguments: ["", "abc", "a@b", "@b.de", "a@.de", "a@b.", "a b@c.de", "a@b@c.de"])
    func rejectsNonEmails(_ text: String) {
        #expect(!AuthModel.looksLikeEmail(text))
    }
}

struct CorrectEntryFunctionTests {
    static let corrected = """
    {"status":"corrected","prompt_version":"v1",
     "corrected_text":"Heute bin ich müde.",
     "corrections":[{"category":"Wortstellung","rule_id":"wortstellung.v2","original":"Heute ich bin",
                     "corrected":"Heute bin ich","explanation":"The verb comes second."}]}
    """

    @Test func correctedResponseBecomesACorrection() throws {
        let outcome = CorrectEntryResponse.outcome(from: Data(Self.corrected.utf8))
        guard case .corrected(let result) = outcome else {
            Issue.record("Expected a correction, got \(outcome)")
            return
        }
        #expect(result.correctedText == "Heute bin ich müde.")
        #expect(result.corrections.map(\.ruleID) == ["wortstellung.v2"])
        #expect(result.corrections.first?.category == .wortstellung)
    }

    @Test(arguments: [
        #"{"status":"unavailable","reason":"invalid_response"}"#,
        #"{"error":"unauthorized"}"#,
        "not json",
        // Claims success but the correction is invalid: the client checks again.
        #"{"status":"corrected","corrected_text":"","corrections":[]}"#,
        #"{"status":"corrected","corrected_text":"x","corrections":[{"category":"Tempus","rule_id":"a","original":"b","corrected":"c","explanation":"d"}]}"#,
    ])
    func everythingElseIsUnavailable(body: String) {
        #expect(CorrectEntryResponse.outcome(from: Data(body.utf8)) == .unavailable)
    }

    @Test func dailyLimitIsNotAFailure() {
        let body = #"{"status":"unavailable","reason":"daily_limit"}"#
        #expect(CorrectEntryResponse.outcome(from: Data(body.utf8)) == .limitReached)
    }

    @Test func requestBodyUsesSnakeCase() throws {
        let id = try #require(UUID(uuidString: "7C9E6679-7425-40DE-944B-E07FC1F90AE7"))
        let data = try JSONEncoder().encode(CorrectEntryRequest(entryID: id, language: "en"))
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["entry_id"] as? String == "7C9E6679-7425-40DE-944B-E07FC1F90AE7")
        #expect(object["language"] as? String == "en")
    }

    @Test func storedCorrectionIsReadFromTheEntryRow() throws {
        let json = """
        [{"corrected_text":"Heute bin ich müde.","corrected_source":"Heute ich bin müde.",
          "corrections":[{"category":"Wortstellung","rule_id":"wortstellung.v2","original":"Heute ich bin",
                          "corrected":"Heute bin ich","explanation":"The verb comes second."}]},
         {"corrected_text":null,"corrections":null,"corrected_source":null}]
        """
        let rows = try JSONDecoder().decode([EntryCorrectionRow].self, from: Data(json.utf8))
        guard case .corrected(let result) = rows[0].outcome else {
            Issue.record("Expected a stored correction")
            return
        }
        #expect(result.corrections.count == 1)
        #expect(result.sourceText == "Heute ich bin müde.")
        #expect(rows[1].outcome == nil)
    }
}
