import Foundation

/// A word to write a sentence with.
struct SentenceWord: Identifiable, Hashable, Sendable {
    /// The Anki note it comes from.
    let id: String
    let text: String
    /// Empty when the card has none.
    let meaning: String
}

/// Which fields of a note type hold the word and its meaning. Everyone builds cards differently.
struct WordFields: Codable, Hashable, Sendable {
    var word: Int
    var meaning: Int?

    /// A guess from the field names, else the first field and the one after it.
    static func guess(for fields: [String]) -> WordFields {
        func index(of names: [String], except: Int? = nil) -> Int? {
            let lowered = fields.map { $0.lowercased() }
            for name in names {
                if let index = lowered.indices.first(where: { lowered[$0] == name && $0 != except }) { return index }
            }
            return nil
        }
        let word = index(of: ["wort", "word", "vokabel", "deutsch", "german", "từ", "từ vựng", "front", "vorderseite"]) ?? 0
        let meaning = index(of: [
            "bedeutung", "meaning", "übersetzung", "translation", "definition", "nghĩa", "ý nghĩa",
            "back", "rückseite", "english", "englisch", "tiếng việt",
        ], except: word) ?? fields.indices.first { $0 != word }
        return WordFields(word: word, meaning: meaning)
    }
}

/// The words from Anki, out of a file or synced from the computer. `web/src/core/sentenceLibrary.ts` has the same JSON.
struct SentenceLibrary: Codable, Equatable, Sendable {
    struct Note: Codable, Equatable, Sendable {
        let id: String
        let noteType: Int64
        let deck: String
        /// Plain text.
        let fields: [String]
    }

    struct Deck: Identifiable, Hashable, Sendable {
        var id: String { name }
        let name: String
        let count: Int
        /// "Deutsch::Vokabeln" as "Deutsch › Vokabeln".
        var title: String { name.replacingOccurrences(of: "::", with: " › ") }
    }

    private(set) var noteTypes: [AnkiPackage.NoteType] = []
    private(set) var notes: [Note] = []

    /// Decks with at least one word, by name.
    var decks: [Deck] {
        Dictionary(grouping: notes, by: \.deck)
            .map { Deck(name: $0.key, count: $0.value.count) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Takes over a new export. A whole collection replaces everything. A single deck replaces only
    /// the decks it contains.
    mutating func add(_ package: AnkiPackage, isWholeCollection: Bool) {
        let imported = package.notes.map { note in
            Note(id: note.id, noteType: note.noteType, deck: note.deck, fields: note.fields.map(AnkiText.plain))
        }
        if isWholeCollection {
            notes = imported
            noteTypes = package.noteTypes
        } else {
            let decks = Set(imported.map(\.deck))
            let ids = Set(imported.map(\.id))
            notes = notes.filter { !decks.contains($0.deck) && !ids.contains($0.id) } + imported
            let types = Set(package.noteTypes.map(\.id))
            noteTypes = noteTypes.filter { !types.contains($0.id) } + package.noteTypes
        }
        let used = Set(notes.map(\.noteType))
        noteTypes = noteTypes.filter { used.contains($0.id) }.sorted { $0.name < $1.name }
    }

    /// The note types in these decks, whose fields matter for the learner.
    func noteTypes(in decks: Set<String>) -> [AnkiPackage.NoteType] {
        let used = Set(notes.lazy.filter { decks.contains($0.deck) }.map(\.noteType))
        return noteTypes.filter { used.contains($0.id) }
    }

    /// The words of the chosen decks. Notes without a word are left out, and the same word counts once.
    func words(for progress: SentenceProgress) -> [SentenceWord] {
        let fields = Dictionary(uniqueKeysWithValues: noteTypes.map { ($0.id, progress.fields(of: $0)) })
        var seen: Set<String> = []
        return notes.compactMap { note in
            guard progress.decks.contains(note.deck), let choice = fields[note.noteType],
                  let word = Self.word(from: note, choice), seen.insert(word.text.lowercased()).inserted
            else { return nil }
            return word
        }
    }

    /// A card of this type from the chosen decks, to show what the fields hold.
    func example(of type: AnkiPackage.NoteType, in decks: Set<String>, fields: WordFields) -> SentenceWord? {
        notes.lazy
            .filter { $0.noteType == type.id && decks.contains($0.deck) }
            .compactMap { Self.word(from: $0, fields) }
            .first
    }

    private static func word(from note: Note, _ fields: WordFields) -> SentenceWord? {
        guard note.fields.indices.contains(fields.word), !note.fields[fields.word].isEmpty else { return nil }
        let meaning = fields.meaning.flatMap { note.fields.indices.contains($0) ? note.fields[$0] : nil }
        return SentenceWord(id: note.id, text: note.fields[fields.word], meaning: meaning ?? "")
    }
}

/// The learner's choices and what they have practised. Kept when they import again.
struct SentenceProgress: Codable, Equatable, Sendable {
    struct Practised: Codable, Equatable, Sendable {
        var date: Date
        /// The last sentence had a mistake, or didn't fit the word.
        var needsWork: Bool
    }

    /// Names of the chosen decks.
    var decks: Set<String> = []
    /// Only where the learner changed the guess, by note type.
    var fieldChoices: [Int64: WordFields] = [:]
    /// By word id.
    var practised: [String: Practised] = [:]
    var importedAt: Date?
    /// The last sync from the computer that this device has taken over.
    var syncedVersion: String?

    func fields(of type: AnkiPackage.NoteType) -> WordFields {
        if let choice = fieldChoices[type.id], type.fields.indices.contains(choice.word) { return choice }
        return .guess(for: type.fields)
    }

    mutating func record(_ feedback: [(word: SentenceWord, feedback: SentenceFeedback)], at date: Date) {
        for (word, feedback) in feedback {
            practised[word.id] = Practised(date: date, needsWork: feedback.needsWork)
        }
    }
}

/// Picks the words of a round.
enum SentencePicker {
    static let roundSize = 5
    /// Of each round, so new words always have a place.
    static let maxRepeats = 2

    /// First up to two words that went wrong, then new ones at random, then the ones practised
    /// longest ago.
    static func pick<Generator: RandomNumberGenerator>(
        from words: [SentenceWord],
        progress: SentenceProgress,
        count: Int = roundSize,
        using generator: inout Generator
    ) -> [SentenceWord] {
        func date(_ word: SentenceWord) -> Date { progress.practised[word.id]?.date ?? .distantPast }
        let practised = words.filter { progress.practised[$0.id] != nil }.sorted { date($0) < date($1) }
        let missed = practised.filter { progress.practised[$0.id]?.needsWork == true }
        let new = words.filter { progress.practised[$0.id] == nil }.shuffled(using: &generator)

        let repeats = missed.prefix(maxRepeats)
        let rest = new + practised.filter { word in !repeats.contains(word) }
        return Array((repeats + rest).prefix(count)).shuffled(using: &generator)
    }
}
