/// The words the learner sent from Anki on their computer, with the page in `web/`.
struct AnkiSync: Equatable, Sendable {
    /// Changes with every sync. Only compared, never read as a date.
    let version: String
    let library: SentenceLibrary
}

/// Downloads the words synced from the computer.
protocol AnkiSyncService: Sendable {
    /// `nil` when there is nothing newer than `version`, or nothing was ever synced.
    func fetch(newerThan version: String?) async throws -> AnkiSync?
}

/// For mock data, previews and tests.
struct MockAnkiSync: AnkiSyncService {
    var sync: AnkiSync?

    func fetch(newerThan version: String?) async throws -> AnkiSync? {
        sync?.version == version ? nil : sync
    }
}
