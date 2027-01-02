import Foundation
import Testing
@testable import Randnotiz

struct AnkiImportTests {
    @Test(arguments: [AnkiFixtures.current, AnkiFixtures.legacy])
    func readsNotesDecksAndFields(data: Data) throws {
        let package = try AnkiPackage.read(AnkiFixtures.file(data))
        #expect(package.notes.map(\.deck) == ["Deutsch::Vokabeln", "Andere", "Deutsch::Verben"])
        #expect(package.notes[1].fields == ["gehen", "to go"])
        let basic = try #require(package.noteTypes.first { $0.id == package.notes[0].noteType })
        #expect(basic.name == "Basic")
        #expect(basic.fields == ["Front", "Back"])
        #expect(Set(package.notes.map(\.id)).count == 3)
    }

    @Test func bothFormatsGiveTheSameNotes() throws {
        let current = try AnkiPackage.read(AnkiFixtures.file(AnkiFixtures.current))
        let legacy = try AnkiPackage.read(AnkiFixtures.file(AnkiFixtures.legacy))
        #expect(current.notes == legacy.notes)
    }

    @Test func otherAndDamagedFilesAreRefused() throws {
        #expect(throws: AnkiPackage.Failure.notAnki) {
            try AnkiPackage.read(AnkiFixtures.file(Data("Hallo, das ist kein Anki.".utf8)))
        }
        #expect(throws: AnkiPackage.Failure.notAnki) { try AnkiPackage.read(AnkiFixtures.file(Data())) }
        #expect(throws: AnkiPackage.Failure.notAnki) {
            try AnkiPackage.read(AnkiFixtures.file(AnkiFixtures.current.prefix(3000)))
        }
        for offset in stride(from: 60, to: 2000, by: 97) {
            var damaged = AnkiFixtures.current
            damaged[offset] ^= 0xFF
            // Any error is fine, a crash is not.
            _ = try? AnkiPackage.read(AnkiFixtures.file(damaged))
        }
    }

    @Test(arguments: [
        ("<b>der&nbsp;Hund</b><br>", "der Hund"),
        ("dog &amp; hound [sound:hund.mp3]", "dog & hound"),
        ("sich ärgern {{c1::über}}", "sich ärgern über"),
        ("kämpfen {{c1::für::Ziel}}", "kämpfen für"),
        ("{{c1::a {{c2::b::x}} c}}", "a b c"),
        ("<div>eins</div><div>zwei</div>", "eins zwei"),
        ("<style>.a{color:red}</style>Haus", "Haus"),
        ("gr&uuml;n &#228; &#xDF; &bogus; A & B", "grün ä ß &bogus; A & B"),
        ("etw/jdn [Akk]", "etw/jdn [Akk]"),
        ("{{c1::offen", "{{c1::offen"),
    ])
    func fieldsBecomePlainText(field: String, expected: String) {
        #expect(AnkiText.plain(field) == expected)
    }

    @Test func fieldNamesAreGuessed() {
        #expect(WordFields.guess(for: ["Wort", "Bedeutung", "Grammatik", "Satz"]) == WordFields(word: 0, meaning: 1))
        #expect(WordFields.guess(for: ["Meaning", "Word"]) == WordFields(word: 1, meaning: 0))
        #expect(WordFields.guess(for: ["Rank", "Foo"]) == WordFields(word: 0, meaning: 1))
        #expect(WordFields.guess(for: ["Text"]) == WordFields(word: 0, meaning: nil))
    }
}

struct SentenceLibraryTests {
    private func package(_ notes: [(id: String, deck: String, word: String)]) -> AnkiPackage {
        AnkiPackage(
            noteTypes: [.init(id: 1, name: "Basic", fields: ["Front", "Back"])],
            notes: notes.map { .init(id: $0.id, noteType: 1, deck: $0.deck, fields: [$0.word, "meaning"]) }
        )
    }

    @Test func aWholeCollectionReplacesTheOldOne() {
        var library = SentenceLibrary()
        library.add(package([("a", "A", "eins"), ("b", "B", "zwei")]), isWholeCollection: true)
        library.add(package([("a", "A", "eins!"), ("c", "A", "drei")]), isWholeCollection: true)
        #expect(library.notes.map(\.id) == ["a", "c"])
        #expect(library.decks == [.init(name: "A", count: 2)])
    }

    @Test func aSingleDeckKeepsTheOtherDecks() {
        var library = SentenceLibrary()
        library.add(package([("a", "A", "eins"), ("b", "B", "zwei"), ("c", "B", "drei")]), isWholeCollection: true)
        library.add(package([("b", "B", "zwei neu"), ("a", "B", "umgezogen")]), isWholeCollection: false)
        #expect(library.notes.map(\.id) == ["b", "a"])
        library.add(package([("d", "D", "vier")]), isWholeCollection: false)
        #expect(library.decks.map(\.name) == ["B", "D"])
    }

    @Test func wordsComeFromTheChosenDecksOnce() {
        var library = SentenceLibrary()
        library.add(
            package([("a", "A", "eins"), ("b", "A", "Eins"), ("c", "A", " "), ("d", "B", "zwei")]),
            isWholeCollection: true
        )
        #expect(library.words(for: SentenceProgress(decks: ["A"])).map(\.id) == ["a"])
        #expect(library.words(for: SentenceProgress(decks: ["A", "B"])).map(\.id) == ["a", "d"])
        let swapped = SentenceProgress(decks: ["A"], fieldChoices: [1: WordFields(word: 1, meaning: 0)])
        #expect(library.words(for: swapped) == [SentenceWord(id: "a", text: "meaning", meaning: "eins")])
    }

    @Test func aRoundMixesMissedNewAndOldWords() {
        let words = (0..<10).map { SentenceWord(id: "\($0)", text: "w\($0)", meaning: "") }
        var progress = SentenceProgress()
        let day = Date(timeIntervalSince1970: 1_000_000)
        // 0 to 2 went wrong, 3 to 7 went well, 8 and 9 are new.
        for index in 0..<8 {
            progress.practised["\(index)"] = .init(date: day + Double(index), needsWork: index < 3)
        }
        var generator = SystemRandomNumberGenerator()
        let picked = SentencePicker.pick(from: words, progress: progress, using: &generator)
        #expect(Set(picked.map(\.id)) == ["0", "1", "8", "9", "2"])
        #expect(SentencePicker.pick(from: Array(words.prefix(2)), progress: progress, using: &generator).count == 2)
        #expect(SentencePicker.pick(from: [], progress: progress, using: &generator).isEmpty)
    }

    @Test func changedWordsAreMarked() {
        let parts = SentenceDiff.parts(of: "Ich gebe dir Bescheid.", comparedTo: "Ich gebe dich  Bescheid.")
        #expect(parts.filter(\.isNew).map(\.text) == ["dir"])
        #expect(SentenceDiff.parts(of: "Gut so.", comparedTo: "Gut so.").allSatisfy { !$0.isNew })
    }

    @Test func importsKeepChoicesAndProgress() async throws {
        let directory = URL.temporaryDirectory.appending(path: "sentences-\(UUID().uuidString)")
        let store = SentenceStore(directory: directory)
        var (library, progress) = try await store.importPackage(at: AnkiFixtures.file(AnkiFixtures.current))
        #expect(library.decks.map(\.title) == ["Andere", "Deutsch › Verben", "Deutsch › Vokabeln"])
        #expect(progress.decks.isEmpty)

        progress.decks = ["Deutsch::Vokabeln", "Deutsch::Verben", "Gone"]
        let words = library.words(for: progress)
        #expect(words.map(\.text) == ["der Hund", "sich ärgern über"])
        #expect(words.map(\.meaning) == ["dog & hound", ""])
        let feedback = SentenceFeedback(
            corrected: "x", spellingOK: false, meaningOK: true, naturalOK: true, naturalVersion: nil, explanation: ""
        )
        progress.record([(words[0], feedback)], at: .now)
        await store.save(progress)

        // As after a restart, with the older format.
        let again = SentenceStore(directory: directory)
        #expect(await again.load().library == library)
        (library, progress) = try await again.importPackage(at: AnkiFixtures.file(AnkiFixtures.legacy))
        #expect(progress.decks == ["Deutsch::Vokabeln", "Deutsch::Verben"])
        #expect(progress.practised[words[0].id]?.needsWork == true)

        // A wrong file changes nothing.
        await #expect(throws: AnkiPackage.Failure.notAnki) {
            _ = try await again.importPackage(at: AnkiFixtures.file(Data("x".utf8)))
        }
        #expect(await again.load().library == library)

        await again.clear()
        #expect(await SentenceStore(directory: directory).load().library.notes.isEmpty)
    }
}

struct AnkiSyncTests {
    /// As the page in `web/` writes it and PostgREST returns it.
    private func sync(_ version: String, decks: [String]) throws -> AnkiSync {
        let notes = decks.enumerated().map { index, deck in
            #"{"id":"\#(index + 1)","noteType":1483883011648,"deck":"\#(deck)","fields":["Wort \#(index)","word"]}"#
        }
        let json = """
            {"synced_at":"\(version)","library":{"notes":[\(notes.joined(separator: ","))],
            "noteTypes":[{"id":1483883011648,"name":"Basic","fields":["Front","Back"]}]}}
            """
        let row = try JSONDecoder().decode(AnkiSyncRow.self, from: Data(json.utf8))
        return AnkiSync(version: row.syncedAt, library: row.library)
    }

    private func store() -> SentenceStore {
        SentenceStore(directory: .temporaryDirectory.appending(path: "sync-\(UUID().uuidString)"))
    }

    @Test func newDecksAreTickedAndProgressStays() async throws {
        let store = store()
        var (library, progress) = try await store.apply(sync("1", decks: ["A", "B"]))
        #expect(progress.decks == ["A", "B"])
        #expect(progress.syncedVersion == "1")
        #expect(library.words(for: progress).map(\.text) == ["Wort 0", "Wort 1"])

        // The learner unticks B here. It stays so, while C is new.
        progress.decks = ["A"]
        progress.practised["1"] = .init(date: .now, needsWork: true)
        await store.save(progress)
        (library, progress) = try await store.apply(sync("2", decks: ["A", "B", "C"]))
        #expect(progress.decks == ["A", "C"])
        #expect(progress.practised["1"]?.needsWork == true)

        (library, progress) = try await store.apply(sync("3", decks: ["B"]))
        #expect(library.decks.map(\.name) == ["B"])
        #expect(progress.decks == ["B"], "Something must be ticked")
    }

    @Test @MainActor func theScreenTakesOverOnlyNewSyncs() async throws {
        let store = store()
        func model(_ sync: AnkiSync?) -> SentenceHomeModel {
            SentenceHomeModel(
                store: store, service: MockSentenceChecker(latency: .zero), ankiSync: MockAnkiSync(sync: sync)
            )
        }
        let first = model(try sync("1", decks: ["A"]))
        #expect(!first.isSynced)
        await first.load()
        #expect(first.isSynced)
        #expect(first.canStart)

        // A file picked afterwards stays until the next sync.
        await first.importFile(at: try AnkiFixtures.file(AnkiFixtures.current))
        await first.load()
        #expect(first.decks.count > 1)
        let second = model(try sync("2", decks: ["A"]))
        await second.load()
        #expect(second.decks.map(\.name) == ["A"])

        let offline = model(nil)
        await offline.load()
        #expect(offline.decks.map(\.name) == ["A"])
    }
}

struct CheckSentencesCodingTests {
    private let word = SentenceWord(id: "1", text: "der Hund", meaning: "dog")

    @Test func theRequestMatchesTheFunction() throws {
        let request = CheckSentencesRequest(
            [WrittenSentence(word: word, text: "Der Hund schläft.")], level: .b1, language: .vietnamese, day: "2026-12-31"
        )
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? NSDictionary
        #expect(json == [
            "day": "2026-12-31", "language": "vi", "level": "B1",
            "items": [["word": "der Hund", "meaning": "dog", "sentence": "Der Hund schläft."]],
        ])
    }

    @Test func theDayFollowsTheTimeZone() throws {
        let date = Date(timeIntervalSince1970: 1_798_740_000) // 2026-12-31 18:00 UTC
        #expect(CheckSentencesRequest.day(of: date, timeZone: try #require(TimeZone(identifier: "UTC"))) == "2026-12-31")
        #expect(
            CheckSentencesRequest.day(of: date, timeZone: try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh")))
                == "2027-01-01"
        )
    }

    @Test func responsesAreCheckedAgain() {
        let result = """
            {"corrected":"a","spelling_ok":true,"meaning_ok":false,"natural_ok":true,"natural_version":null,"explanation":""}
            """
        func outcome(_ body: String, count: Int = 1) -> SentenceCheckOutcome {
            CheckSentencesResponse.outcome(from: Data(body.utf8), count: count)
        }
        guard case .checked(let feedback) = outcome("{\"status\":\"checked\",\"results\":[\(result)]}") else {
            Issue.record("not checked")
            return
        }
        #expect(feedback[0].needsWork)
        #expect(feedback[0].naturalVersion == nil)
        #expect(outcome("{\"status\":\"checked\",\"results\":[\(result)]}", count: 2) == .unavailable)
        #expect(outcome("{\"status\":\"unavailable\",\"reason\":\"daily_limit\"}") == .limitReached)
        #expect(outcome("{\"status\":\"unavailable\",\"reason\":\"in_progress\"}") == .unavailable)
        #expect(outcome("<html>") == .unavailable)
    }
}

@MainActor
struct SentenceModelTests {
    private func makeModel(_ service: MockSentenceChecker) -> (SentenceHomeModel, SentenceStore) {
        let store = SentenceStore.preview
        return (SentenceHomeModel(store: store, service: service), store)
    }

    @Test func aRoundIsCheckedAndRemembered() async throws {
        let (model, store) = makeModel(MockSentenceChecker(latency: .zero, checksLeft: 1))
        await model.load()
        #expect(model.words.count == 4)
        #expect(model.checksLeft == 1)
        model.start(level: .b1)
        let round = try #require(model.round)
        #expect(round.words.count == 4)

        for index in 0..<4 {
            await round.goOn()
            #expect(round.index == index, "A blank sentence must not go on")
            round.text = index == 0 ? "klein" : "Das ist gut."
            await round.goOn()
        }
        guard case .checked(let feedback) = round.phase else {
            Issue.record("not checked")
            return
        }
        #expect(feedback.map(\.needsWork) == [true, false, false, false])
        #expect(model.progress.practised[round.words[0].id]?.needsWork == true)
        #expect(!round.hasUncheckedText)

        model.round = nil
        #expect(model.checksLeft == 0)
        model.start(level: .b1)
        #expect(model.round == nil)
        while await store.load().progress.practised.isEmpty { await Task.yield() }
    }

    @Test func aFailedCheckKeepsTheSentences() async throws {
        let (model, _) = makeModel(MockSentenceChecker(latency: .zero, isOffline: true))
        await model.load()
        // Unknown, so the learner may try.
        #expect(model.checksLeft == nil)
        model.start(level: .a2)
        let round = try #require(model.round)
        for _ in round.words {
            round.text = "Hallo."
            await round.goOn()
        }
        #expect(round.phase == .writing)
        #expect(round.problem == .unavailable)
        #expect(round.texts.allSatisfy { $0 == "Hallo." })
        #expect(model.progress.practised.isEmpty)
        round.back()
        #expect(round.index == 2)
    }

    @Test func aWordCanBeSwappedUntilNoneIsLeft() async throws {
        let (model, _) = makeModel(MockSentenceChecker(latency: .zero))
        await model.load()
        for deck in model.decks where !model.progress.decks.contains(deck.name) { await model.toggle(deck) }
        #expect(model.words.count == 6)
        model.start(level: .a2)
        let round = try #require(model.round)
        #expect(round.words.count == 5)
        let first = round.word
        round.text = "Weg damit"
        round.swapWord()
        #expect(round.word != first)
        #expect(round.text.isEmpty)
        let second = round.word
        round.swapWord()
        #expect(round.word == second)
    }

    @Test func importProblemsAreNamed() async throws {
        let model = SentenceHomeModel(
            store: SentenceStore(directory: .temporaryDirectory.appending(path: UUID().uuidString)),
            service: MockSentenceChecker(latency: .zero)
        )
        await model.load()
        #expect(!model.hasWords)
        await model.importFile(at: try AnkiFixtures.file(Data("x".utf8)))
        #expect(model.importProblem == .notAnki)
        await model.importFile(at: try AnkiFixtures.file(AnkiFixtures.current))
        #expect(model.importProblem == nil)
        #expect(model.decks.count == 3)
        #expect(!model.canStart)
        await model.toggle(model.decks[0])
        #expect(model.canStart)
    }
}
