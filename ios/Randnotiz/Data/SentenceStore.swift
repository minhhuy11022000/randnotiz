import Foundation

/// Keeps the imported words and the learner's progress in two files on this device. The library is
/// large and changes only with an import, the progress is small and changes with every round.
actor SentenceStore {
    static let standard = SentenceStore(directory: .applicationSupportDirectory)

    private let libraryFile: URL
    private let progressFile: URL
    private var loaded: (library: SentenceLibrary, progress: SentenceProgress)?

    /// Starts with `initial` instead of the files, if given.
    init(directory: URL, initial: (library: SentenceLibrary, progress: SentenceProgress)? = nil) {
        libraryFile = directory.appending(path: "sentence-library.json")
        progressFile = directory.appending(path: "sentence-progress.json")
        loaded = initial
    }

    func load() -> (library: SentenceLibrary, progress: SentenceProgress) {
        if let loaded { return loaded }
        let result = (
            library: Self.read(SentenceLibrary.self, from: libraryFile) ?? SentenceLibrary(),
            progress: Self.read(SentenceProgress.self, from: progressFile) ?? SentenceProgress()
        )
        loaded = result
        return result
    }

    /// Reads an Anki export and adds its words. Progress and choices stay.
    func importPackage(at url: URL, now: Date = .now) throws -> (library: SentenceLibrary, progress: SentenceProgress) {
        // A file picked in Files is only readable between these two calls.
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }

        let package = try AnkiPackage.read(url)
        var (library, progress) = load()
        library.add(package, isWholeCollection: url.pathExtension.lowercased() == "colpkg")
        progress.importedAt = now
        let decks = library.decks
        progress.decks.formIntersection(decks.map(\.name))
        // With one deck there is nothing to choose.
        if decks.count == 1 { progress.decks = Set(decks.map(\.name)) }

        try Self.write(library, to: libraryFile)
        loaded = (library, progress)
        save(progress)
        return (library, progress)
    }

    /// Takes over the words synced from the computer. They replace all others. Progress stays.
    func apply(_ sync: AnkiSync, now: Date = .now) throws -> (library: SentenceLibrary, progress: SentenceProgress) {
        let old = load().library
        var progress = load().progress
        let decks = Set(sync.library.decks.map(\.name))
        // The learner has just chosen these decks on the computer, so new ones are ticked here too.
        progress.decks = progress.decks.intersection(decks).union(decks.subtracting(old.decks.map(\.name)))
        // Words from a file are often the whole collection, where no deck is new.
        if progress.decks.isEmpty { progress.decks = decks }
        progress.importedAt = now
        progress.syncedVersion = sync.version

        try Self.write(sync.library, to: libraryFile)
        loaded = (sync.library, progress)
        save(progress)
        return (sync.library, progress)
    }

    func save(_ progress: SentenceProgress) {
        let library = load().library
        loaded = (library, progress)
        // Without the file the choices still last until the app closes.
        try? Self.write(progress, to: progressFile)
    }

    /// Called on sign-out, so another account doesn't see these words.
    func clear() {
        loaded = nil
        try? FileManager.default.removeItem(at: libraryFile)
        try? FileManager.default.removeItem(at: progressFile)
    }

    private static func read<Value: Decodable>(_ type: Value.Type, from file: URL) -> Value? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func write(_ value: some Encodable, to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: file, options: .atomic)
    }
}
