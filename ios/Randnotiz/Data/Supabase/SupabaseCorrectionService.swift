import Foundation
import OSLog
import Supabase

/// Corrections from the `correct-entry` Edge Function (plan section 5.3).
/// The function calls the AI, validates and stores the result, and writes the
/// error events. The app never sees the AI provider or its key.
struct SupabaseCorrectionService: CorrectionService {
    static let functionName = "correct-entry"

    let client: SupabaseClient
    /// The language of the explanations. `nil` follows the interface language picked
    /// in Settings, read at request time so a switch applies to the next save.
    var explanationLanguage: String?

    func requestCorrection(for entry: Entry) async -> CorrectionOutcome {
        let body = CorrectEntryRequest(
            entryID: entry.id,
            language: explanationLanguage ?? AppLanguage.current().rawValue
        )
        do {
            let data = try await client.functions.invoke(
                Self.functionName,
                options: FunctionInvokeOptions(body: body)
            ) { data, _ in data }
            return CorrectEntryResponse.outcome(from: data)
        } catch is CancellationError {
            return .unavailable
        } catch {
            // The entry is already saved, so any failure only means "no correction yet".
            let status: Int? = if case FunctionsError.httpError(let code, _) = error { code } else { nil }
            Logger.supabase.error("""
                correct-entry failed: \
                \(String(reflecting: type(of: error)), privacy: .public) \
                status \(status.map(String.init) ?? "-", privacy: .public)
                """)
            return .unavailable
        }
    }

    func storedCorrection(for entryID: UUID) async -> CorrectionOutcome? {
        do {
            let rows: [EntryCorrectionRow] = try await client.from("entries")
                .select("corrected_text, corrections, corrected_source")
                .eq("id", value: entryID)
                .limit(1)
                .execute()
                .value
            return rows.first?.outcome
        } catch {
            // Nothing stored that we can read: the result screen asks for a new correction.
            Logger.supabase.error("storedCorrection failed: \(String(reflecting: type(of: error)), privacy: .public)")
            return nil
        }
    }
}

/// The body sent to `correct-entry`.
struct CorrectEntryRequest: Encodable, Sendable {
    let entryID: UUID
    let language: String

    enum CodingKeys: String, CodingKey {
        case entryID = "entry_id"
        case language
    }
}

/// The body `correct-entry` returns:
/// `{"status":"corrected","corrected_text":…,"corrections":[…],"prompt_version":…}`
/// or `{"status":"unavailable","reason":…}`.
enum CorrectEntryResponse {
    private struct Status: Decodable {
        let status: String
        let reason: String?
    }

    /// Validates again on the client, so a bad server response is shown as unavailable, never half-drawn.
    static func outcome(from data: Data) -> CorrectionOutcome {
        guard let status = try? JSONDecoder().decode(Status.self, from: data) else { return .unavailable }
        if status.reason == "daily_limit" { return .limitReached }
        guard status.status == "corrected" else { return .unavailable }
        do {
            return .corrected(try CorrectionResponseValidator.validate(data))
        } catch {
            Logger.supabase.error("correct-entry returned an invalid correction: \(String(describing: error), privacy: .public)")
            return .unavailable
        }
    }
}

/// The correction columns of `public.entries` (migrations 0003 and 0011).
struct EntryCorrectionRow: Decodable, Sendable {
    let correctedText: String?
    let corrections: [Correction]?
    let correctedSource: String?

    enum CodingKeys: String, CodingKey {
        case correctedText = "corrected_text"
        case corrections
        case correctedSource = "corrected_source"
    }

    /// `nil` when the entry has no stored correction. An unavailable result is never stored.
    var outcome: CorrectionOutcome? {
        guard let correctedText, let corrections else { return nil }
        return .corrected(CorrectionResult(
            correctedText: correctedText,
            corrections: corrections,
            sourceText: correctedSource
        ))
    }
}
