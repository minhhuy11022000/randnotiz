import Foundation
import SQLite3

/// What Randnotiz takes from an Anki export (`.colpkg` or `.apkg`).
struct AnkiPackage: Equatable, Sendable {
    struct NoteType: Codable, Hashable, Identifiable, Sendable {
        let id: Int64
        let name: String
        let fields: [String]
    }

    struct Note: Equatable, Sendable {
        /// Anki's note id. The same in every export and in AnkiConnect (web/).
        let id: String
        let noteType: Int64
        /// Full name, for example "Deutsch::Vokabeln".
        let deck: String
        /// As stored in Anki, with HTML.
        let fields: [String]
    }

    enum Failure: Error, Equatable {
        /// Some other file.
        case notAnki
        /// An Anki file that couldn't be read, for example because it is damaged.
        case unreadable
    }

    let noteTypes: [NoteType]
    let notes: [Note]

    /// Reads the package at `url`. Takes a moment for large collections, so never call it on the main actor.
    static func read(_ url: URL) throws -> AnkiPackage {
        let archive: ZipArchive
        do {
            archive = try ZipArchive(url: url)
        } catch is ZipArchive.Failure {
            throw Failure.notAnki
        }
        // Newest format first: newer packages also hold an old collection that only says "please update".
        guard let name = ["collection.anki21b", "collection.anki21", "collection.anki2"].first(where: archive.contains)
        else { throw Failure.notAnki }

        let file = URL.temporaryDirectory.appending(path: "anki-\(UUID().uuidString).db")
        defer { try? FileManager.default.removeItem(at: file) }
        do {
            try unpack(name, from: archive, to: file)
            let database = try AnkiDatabase(file: file)
            return AnkiPackage(noteTypes: try database.noteTypes(), notes: try database.notes())
        } catch {
            throw Failure.unreadable
        }
    }

    private static func unpack(_ name: String, from archive: ZipArchive, to file: URL) throws {
        guard FileManager.default.createFile(atPath: file.path, contents: nil) else { throw Failure.unreadable }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        if name.hasSuffix("b") {
            let unpacker = try ZstandardUnpacker()
            try archive.read(name) { packed in
                try unpacker.unpack(packed) { try handle.write(contentsOf: $0) }
            }
            try unpacker.finish()
        } else {
            try archive.read(name) { try handle.write(contentsOf: $0) }
        }
    }
}

/// The SQLite database inside a package.
private final class AnkiDatabase {
    private var handle: OpaquePointer?

    init(file: URL) throws {
        guard sqlite3_open_v2(file.path, &handle, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            sqlite3_close(handle)
            throw AnkiPackage.Failure.unreadable
        }
        // Anki's own sort order. SQLite refuses queries on some tables without it. Nothing here depends on it.
        sqlite3_create_collation(handle, "unicase", SQLITE_UTF8, nil) { _, lengthA, a, lengthB, b in
            guard let a, let b else { return lengthA - lengthB }
            let order = memcmp(a, b, Int(min(lengthA, lengthB)))
            return order == 0 ? lengthA - lengthB : order
        }
    }

    deinit { sqlite3_close(handle) }

    func noteTypes() throws -> [AnkiPackage.NoteType] {
        if try usesTables {
            var fields: [Int64: [String]] = [:]
            try query("select ntid, name from fields order by ntid, ord") {
                fields[$0.number(0), default: []].append($0.text(1))
            }
            var types: [AnkiPackage.NoteType] = []
            try query("select id, name from notetypes order by id") {
                let id = $0.number(0)
                types.append(.init(id: id, name: $0.text(1), fields: fields[id] ?? []))
            }
            return types
        }
        // Older collections keep everything as JSON in one row.
        struct Model: Decodable {
            struct Field: Decodable {
                let name: String
                let ord: Int?
            }
            let name: String
            let flds: [Field]
        }
        return try json([String: Model].self, column: "models").compactMap { key, model in
            Int64(key).map { id in
                let fields = model.flds.sorted { ($0.ord ?? 0) < ($1.ord ?? 0) }.map(\.name)
                return .init(id: id, name: model.name, fields: fields)
            }
        }
        .sorted { $0.id < $1.id }
    }

    /// Notes with at least one card. A note belongs to the deck of its first card.
    func notes() throws -> [AnkiPackage.Note] {
        let decks = try deckNames()
        var notes: [AnkiPackage.Note] = []
        // A card in a filtered deck keeps its real deck in `odid`. With min(), SQLite takes the
        // other columns from the same row.
        try query("""
            select n.id, n.mid, n.flds, case when c.odid <> 0 then c.odid else c.did end, min(c.ord)
              from notes n join cards c on c.nid = n.id
             group by n.id order by n.id
            """) { row in
            guard let deck = decks[row.number(3)] else { return }
            notes.append(.init(
                id: row.text(0),
                noteType: row.number(1),
                deck: deck,
                fields: row.text(2).components(separatedBy: "\u{1F}")
            ))
        }
        return notes
    }

    private func deckNames() throws -> [Int64: String] {
        if try usesTables {
            var names: [Int64: String] = [:]
            try query("select id, name from decks") {
                names[$0.number(0)] = $0.text(1).replacingOccurrences(of: "\u{1F}", with: "::")
            }
            return names
        }
        struct Deck: Decodable { let name: String }
        let decks = try json([String: Deck].self, column: "decks")
        return Dictionary(uniqueKeysWithValues: decks.compactMap { key, deck in Int64(key).map { ($0, deck.name) } })
    }

    // MARK: SQLite

    private struct Row {
        let statement: OpaquePointer?
        func number(_ column: Int32) -> Int64 { sqlite3_column_int64(statement, column) }
        func text(_ column: Int32) -> String { sqlite3_column_text(statement, column).map { String(cString: $0) } ?? "" }
    }

    private var usesTables: Bool {
        get throws {
            var found = false
            try query("select 1 from sqlite_master where type = 'table' and name = 'notetypes'") { _ in found = true }
            return found
        }
    }

    private func json<Value: Decodable>(_ type: Value.Type, column: String) throws -> Value {
        var text = ""
        try query("select \(column) from col") { text = $0.text(0) }
        return try JSONDecoder().decode(type, from: Data(text.utf8))
    }

    private func query(_ sql: String, row: (Row) -> Void) throws {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
            throw AnkiPackage.Failure.unreadable
        }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: row(Row(statement: statement))
            case SQLITE_DONE: return
            default: throw AnkiPackage.Failure.unreadable
            }
        }
    }
}
