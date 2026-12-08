import Foundation
import Testing
@testable import Randnotiz

struct WordCounterTests {
    @Test(arguments: [
        ("", 0),
        ("   ", 0),
        ("Hallo", 1),
        ("Ich bin müde, aber glücklich.", 5),
        ("Die Straße ist groß.", 4),
    ])
    func counts(text: String, expected: Int) {
        #expect(WordCounter.count(text) == expected)
    }
}

struct CorrectionResponseValidatorTests {
    @Test func validResponse() throws {
        let json = """
        {"corrected_text":"Ich war mit meiner Freundin im Park.","corrections":[
          {"category":"Kasus","rule_id":"kasus.dativ.mit","original":"mit meine Freundin",
           "corrected":"mit meiner Freundin","explanation":"„mit“ takes the dative."}]}
        """
        let result = try CorrectionResponseValidator.validate(Data(json.utf8))
        #expect(result.corrections.first?.category == .kasus)
    }

    @Test func noCorrectionsIsValid() throws {
        let json = #"{"corrected_text":"Alles gut.","corrections":[]}"#
        let result = try CorrectionResponseValidator.validate(Data(json.utf8))
        #expect(result.corrections.isEmpty)
    }

    @Test func malformedJSONFails() {
        #expect(throws: CorrectionResponseValidator.ValidationError.malformedJSON) {
            try CorrectionResponseValidator.validate(Data("not json".utf8))
        }
    }

    @Test func unknownCategoryFails() {
        let json = """
        {"corrected_text":"x","corrections":[{"category":"Grammar","rule_id":"r","original":"a","corrected":"b","explanation":"e"}]}
        """
        #expect(throws: CorrectionResponseValidator.ValidationError.malformedJSON) {
            try CorrectionResponseValidator.validate(Data(json.utf8))
        }
    }

    @Test func emptyFieldFails() {
        let json = """
        {"corrected_text":"x","corrections":[{"category":"Genus","rule_id":"r","original":"a","corrected":"b","explanation":" "}]}
        """
        #expect(throws: CorrectionResponseValidator.ValidationError.emptyField(index: 0)) {
            try CorrectionResponseValidator.validate(Data(json.utf8))
        }
    }

    @Test func emptyCorrectedTextFails() {
        #expect(throws: CorrectionResponseValidator.ValidationError.emptyCorrectedText) {
            try CorrectionResponseValidator.validate(Data(#"{"corrected_text":"","corrections":[]}"#.utf8))
        }
    }
}

struct TranscriptEditRatioTests {
    @Test func identicalTextIsZero() {
        #expect(TranscriptEditRatio.compute(rawTranscript: "Hallo Welt", savedText: "Hallo Welt") == 0)
    }

    @Test func oneCharacterChanged() {
        // "Strasse" to "Straße": two characters become one, distance 2, raw length 7.
        let ratio = TranscriptEditRatio.compute(rawTranscript: "Strasse", savedText: "Straße")
        #expect(abs(ratio - 2.0 / 7.0) < 0.0001)
    }

    @Test func emptyTranscript() {
        #expect(TranscriptEditRatio.compute(rawTranscript: "", savedText: "") == 0)
        #expect(TranscriptEditRatio.compute(rawTranscript: "", savedText: "Hallo") == 1)
    }
}

struct TrendServiceTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    private func event(_ rule: String, _ category: ErrorCategory, entry: UUID, daysAgo: Int, artifact: Bool = false, now: Date) -> ErrorEvent {
        ErrorEvent(
            id: UUID(), userID: UUID(), entryID: entry, category: category, ruleID: rule,
            entryErrorCount: 1, entryWordCount: 20, inputMethod: artifact ? .voice : .typed,
            possibleSTTArtifact: artifact, transcriptEditRatio: nil, promptVersion: "test",
            createdAt: calendar.date(byAdding: .day, value: -daysAgo, to: now)!
        )
    }

    @Test func recurringNeedsThreeDistinctEntries() {
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        let a = UUID(), b = UUID(), c = UUID()
        let events = [
            event("kasus.dativ.mit", .kasus, entry: a, daysAgo: 1, now: now),
            event("kasus.dativ.mit", .kasus, entry: a, daysAgo: 1, now: now),
            event("kasus.dativ.mit", .kasus, entry: b, daysAgo: 5, now: now),
            event("genus.chen", .genus, entry: a, daysAgo: 1, now: now),
            event("genus.chen", .genus, entry: b, daysAgo: 5, now: now),
            event("genus.chen", .genus, entry: c, daysAgo: 40, now: now), // outside the 30-day window
        ]
        #expect(TrendService.recurringErrors(events: events, includeVoicePunctuation: true, now: now, calendar: calendar).isEmpty)

        let withThird = events + [event("kasus.dativ.mit", .kasus, entry: c, daysAgo: 10, now: now)]
        let recurring = TrendService.recurringErrors(events: withThird, includeVoicePunctuation: true, now: now, calendar: calendar)
        #expect(recurring.map(\.ruleID) == ["kasus.dativ.mit"])
        #expect(recurring.first?.entryCount == 3)
    }

    @Test func voiceArtifactsAreHiddenByDefault() {
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        let events = [
            event("komma", .other, entry: UUID(), daysAgo: 1, artifact: true, now: now),
            event("kasus", .kasus, entry: UUID(), daysAgo: 1, now: now),
        ]
        let hidden = TrendService.weeklyCounts(events: events, includeVoicePunctuation: false, calendar: calendar)
        let shown = TrendService.weeklyCounts(events: events, includeVoicePunctuation: true, calendar: calendar)
        #expect(hidden.map(\.category) == [.kasus])
        #expect(shown.reduce(0) { $0 + $1.count } == 2)
    }
}

struct MockCorrectorTests {
    @Test func correctsKnownFragments() {
        let (result, _) = MockCorrector.correct("Heute ich bin mit meine Freundin im Park gewesen.")
        #expect(result.correctedText == "Heute bin ich mit meiner Freundin im Park gewesen.")
        #expect(Set(result.corrections.map(\.category)) == [.wortstellung, .kasus])
    }

    @Test func cleanTextHasNoCorrections() {
        let text = "Wir sind mit dem Fahrrad an den See gefahren."
        let (result, _) = MockCorrector.correct(text)
        #expect(result.correctedText == text)
        #expect(result.corrections.isEmpty)
    }
}
