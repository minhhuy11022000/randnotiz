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

struct CorrectionGroupTests {
    private func correction(_ original: String, rule: String = "rechtschreibung.sonstiges") -> Correction {
        Correction(category: .rechtschreibung, ruleID: rule, original: original, corrected: "x", explanation: "e")
    }

    @Test func identicalCorrectionsShareACardInFirstSeenOrder() {
        let groups = CorrectionGroup.grouping([correction("a"), correction("b"), correction("c"), correction("b")])
        #expect(groups.map(\.correction.original) == ["a", "b", "c"])
        #expect(groups.map(\.count) == [1, 2, 1])
    }

    @Test func differentRulesOnTheSameFragmentStaySeparate() {
        let groups = CorrectionGroup.grouping([correction("a"), correction("a", rule: "rechtschreibung.umlaut")])
        #expect(groups.map(\.count) == [1, 1])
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
        let hidden = TrendService.weeklyCounts(events: events, correctedEntryDates: [], includeVoicePunctuation: false, calendar: calendar)
        let shown = TrendService.weeklyCounts(events: events, correctedEntryDates: [], includeVoicePunctuation: true, calendar: calendar)
        #expect(hidden.map(\.category) == [.kasus])
        #expect(shown.reduce(0) { $0 + $1.count } == 2)
    }

    private func day(_ string: String) -> Date {
        calendar.date(byAdding: .hour, value: 20, to: PostgresDates.day(from: string, calendar: calendar)!)!
    }

    /// Synthetic events with every expected number counted by hand (plan section 6, "Verify").
    /// Weeks start on Monday: 9, 16, 23 and 30 November 2026.
    @Test func chartAndRecurringListMatchAHandCount() {
        var calendar = calendar
        calendar.firstWeekday = 2
        let now = day("2026-12-02")
        let entries = ["2026-11-10", "2026-11-12", "2026-11-24", "2026-11-29", "2026-11-30", "2026-12-01"]
            .map { (id: UUID(), date: day($0)) }

        func event(_ rule: String, _ category: ErrorCategory, entry: Int, artifact: Bool = false) -> ErrorEvent {
            ErrorEvent(
                id: UUID(), userID: UUID(), entryID: entries[entry].id, category: category, ruleID: rule,
                entryErrorCount: 1, entryWordCount: 20, inputMethod: artifact ? .voice : .typed,
                possibleSTTArtifact: artifact, transcriptEditRatio: nil, promptVersion: "test",
                createdAt: entries[entry].date
            )
        }
        let events = [
            event("kasus.dativ.mit", .kasus, entry: 0),
            event("kasus.dativ.mit", .kasus, entry: 0),
            event("kasus.dativ.mit", .kasus, entry: 1),
            event("kasus.dativ.mit", .kasus, entry: 4),
            event("kasus.sonstiges", .kasus, entry: 0),
            event("kasus.sonstiges", .kasus, entry: 1),
            event("kasus.sonstiges", .kasus, entry: 4),
            event("genus.artikel", .genus, entry: 3),
            event("genus.artikel", .genus, entry: 4),
            event("zeichensetzung.komma.dass", .other, entry: 2, artifact: true),
            event("zeichensetzung.komma.dass", .other, entry: 3, artifact: true),
            event("zeichensetzung.komma.dass", .other, entry: 4, artifact: true),
            event("zeichensetzung.komma.dass", .other, entry: 5, artifact: true),
        ]

        let counts = TrendService.weeklyCounts(
            events: events, correctedEntryDates: entries.map(\.date), includeVoicePunctuation: false, calendar: calendar
        )
        func series(_ category: ErrorCategory) -> [String] {
            counts.filter { $0.category == category }
                .map { "\(PostgresDates.dayString(from: $0.weekStart, calendar: calendar)): \($0.count)" }
        }
        // Nothing was written in the week of 16 November, so it has no point at all.
        #expect(series(.kasus) == ["2026-11-09: 5", "2026-11-23: 0", "2026-11-30: 2"])
        #expect(series(.genus) == ["2026-11-09: 0", "2026-11-23: 1", "2026-11-30: 1"])
        #expect(series(.other).isEmpty)

        let typed = TrendService.recurringErrors(events: events, includeVoicePunctuation: false, now: now, calendar: calendar)
        #expect(typed.map { "\($0.ruleID): \($0.entryCount)" } == ["kasus.dativ.mit: 3"])
        #expect(typed.first?.occurrences.map(\.entryID) == [4, 1, 0].map { entries[$0].id })
        #expect(typed.first?.lastSeen == entries[4].date)

        let all = TrendService.recurringErrors(events: events, includeVoicePunctuation: true, now: now, calendar: calendar)
        #expect(all.map { "\($0.ruleID): \($0.entryCount)" } == ["zeichensetzung.komma.dass: 4", "kasus.dativ.mit: 3"])
    }

    @Test func windowStartsOnAWeekBoundary() {
        var calendar = calendar
        calendar.firstWeekday = 2
        // Wednesday 2 December 2026. The eighth week back starts on Monday 12 October,
        // before the clocks change on 25 October.
        let start = TrendService.windowStart(weeks: 8, now: day("2026-12-02"), calendar: calendar)
        #expect(start == PostgresDates.day(from: "2026-10-12", calendar: calendar))
    }
}

struct RuleTaxonomyTests {
    @Test func everyCategoryHasNamedRulesInTheBundle() {
        let taxonomy = RuleTaxonomy.shared
        #expect(Set(taxonomy.rules.map(\.category)) == Set(ErrorCategory.allCases))
        #expect(taxonomy.name(for: "wortstellung.v2", in: .english) == "Verb in second position in a main clause")
        #expect(taxonomy.name(for: "wortstellung.v2", in: .german) == "Verb an zweiter Stelle im Hauptsatz")
        #expect(taxonomy.name(for: "wortstellung.v2", in: .vietnamese) == "Động từ ở vị trí thứ hai trong câu chính")
    }

    @Test func aRuleFromBeforeTheTaxonomyShowsItsID() {
        #expect(RuleTaxonomy.shared.name(for: "konj.ii", in: .german) == "konj.ii")
    }

    @Test func theMockCorrectorUsesTaxonomyRules() {
        let rules = Dictionary(uniqueKeysWithValues: RuleTaxonomy.shared.rules.map { ($0.id, $0.category) })
        for rule in MockCorrector.rules { #expect(rules[rule.ruleID] == rule.category) }
    }
}

struct RecurringExamplesTests {
    @Test func examplesComeFromStoredCorrectionsOfTheSameRule() async throws {
        let backend = MockBackend(options: .init(latency: .zero))
        let events = try await backend.fetchEvents(since: .distantPast)
        let recurring = TrendService.recurringErrors(events: events, includeVoicePunctuation: true)
        let error = try #require(recurring.first)

        let examples = await RecurringExamples.load(for: error, from: backend)
        #expect(!examples.isEmpty)
        #expect(examples.allSatisfy { $0.correction.ruleID == error.ruleID })
        #expect(examples.map(\.date) == examples.map(\.date).sorted(by: >))
        #expect(Set(examples.map(\.entryID)).isSubset(of: error.occurrences.prefix(RecurringExamples.entryLimit).map(\.entryID)))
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
