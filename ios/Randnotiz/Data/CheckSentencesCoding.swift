import Foundation

/// The body sent to `check-sentences`.
struct CheckSentencesRequest: Encodable, Sendable {
    struct Item: Encodable, Sendable {
        let word: String
        let meaning: String
        let sentence: String
    }

    let day: String
    let language: String
    let level: String
    let items: [Item]

    init(_ sentences: [WrittenSentence], level: PracticeLevel, language: AppLanguage, day: String) {
        self.day = day
        self.language = language.rawValue
        self.level = level.rawValue
        items = sentences.map { Item(word: $0.word.text, meaning: $0.word.meaning, sentence: $0.text) }
    }

    /// The date on this device, always in the calendar the server uses.
    static func day(of date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// The body `check-sentences` returns: `{"status":"checked","results":[…]}`
/// or `{"status":"unavailable","reason":…}`.
enum CheckSentencesResponse {
    private struct Body: Decodable {
        let status: String
        let reason: String?
        let results: [SentenceFeedback]?
    }

    /// Anything unexpected counts as unavailable, so feedback never lands on the wrong sentence.
    static func outcome(from data: Data, count: Int) -> SentenceCheckOutcome {
        guard let body = try? JSONDecoder().decode(Body.self, from: data) else { return .unavailable }
        if body.reason == "daily_limit" { return .limitReached }
        guard body.status == "checked", let results = body.results, results.count == count else { return .unavailable }
        return .checked(results)
    }
}
