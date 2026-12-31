import Foundation
import OSLog
import Supabase

/// Checks sentences with the `check-sentences` Edge Function (docs/plans/3-sentence-practice.md).
struct SupabaseSentenceCheckService: SentenceCheckService {
    static let functionName = "check-sentences"

    let client: SupabaseClient
    var now: @Sendable () -> Date = { .now }

    func check(_ sentences: [WrittenSentence], level: PracticeLevel) async -> SentenceCheckOutcome {
        let request = CheckSentencesRequest(
            sentences, level: level, language: .current(), day: CheckSentencesRequest.day(of: now())
        )
        do {
            let data = try await client.functions.invoke(
                Self.functionName,
                options: FunctionInvokeOptions(body: request)
            ) { data, _ in data }
            return CheckSentencesResponse.outcome(from: data, count: sentences.count)
        } catch {
            let status: Int? = if case FunctionsError.httpError(let code, _) = error { code } else { nil }
            Logger.supabase.error("""
                check-sentences failed: \
                \(String(reflecting: type(of: error)), privacy: .public) \
                status \(status.map(String.init) ?? "-", privacy: .public)
                """)
            return .unavailable
        }
    }

    func checksLeft() async -> Int? {
        do {
            return try await client
                .rpc("sentence_checks_left", params: ["p_day": CheckSentencesRequest.day(of: now())])
                .execute()
                .value
        } catch {
            Logger.supabase.error("sentence_checks_left failed: \(String(reflecting: type(of: error)), privacy: .public)")
            return nil
        }
    }
}
