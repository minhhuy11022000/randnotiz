import Foundation
import Observation
import OSLog

/// State of the "Write sentences" home screen: the imported words, the chosen decks and the round.
@MainActor
@Observable
final class SentenceHomeModel {
    enum ImportProblem: Equatable {
        case notAnki
        case unreadable
        case noWords
    }

    private(set) var isLoaded = false
    private(set) var isImporting = false
    private(set) var library = SentenceLibrary()
    private(set) var progress = SentenceProgress()
    private(set) var decks: [SentenceLibrary.Deck] = []
    /// The words of the chosen decks.
    private(set) var words: [SentenceWord] = []
    /// `nil` while unknown. The learner can still try then.
    private(set) var checksLeft: Int?
    var importProblem: ImportProblem?
    /// The open round, shown full screen.
    var round: SentenceRound?

    private let store: SentenceStore
    private let service: any SentenceCheckService
    private let ankiSync: any AnkiSyncService
    private let now: () -> Date

    init(
        store: SentenceStore,
        service: any SentenceCheckService,
        ankiSync: any AnkiSyncService = MockAnkiSync(),
        now: @escaping () -> Date = { .now }
    ) {
        self.store = store
        self.service = service
        self.ankiSync = ankiSync
        self.now = now
    }

    var hasWords: Bool { !decks.isEmpty }
    /// The words came from the computer, not from a file.
    var isSynced: Bool { progress.syncedVersion != nil }
    var canStart: Bool { !words.isEmpty && checksLeft != 0 && !isImporting }
    /// The note types whose fields the learner can change.
    var noteTypes: [AnkiPackage.NoteType] { library.noteTypes(in: progress.decks) }

    func load() async {
        if !isLoaded {
            let stored = await store.load()
            show(stored.library, stored.progress)
            isLoaded = true
        }
        await pullSync()
        if let left = await service.checksLeft() { checksLeft = left }
    }

    /// Takes over words synced from the computer since the last time. Without a connection the
    /// stored words stay.
    private func pullSync() async {
        do {
            guard let sync = try await ankiSync.fetch(newerThan: progress.syncedVersion) else { return }
            // After a sign-out the words must not come back, and a file being read goes first.
            guard !Task.isCancelled, !isImporting else { return }
            let synced = try await store.apply(sync)
            show(synced.library, synced.progress)
        } catch {
            Logger.supabase.error("Anki sync failed: \(String(reflecting: type(of: error)), privacy: .public)")
        }
    }

    // MARK: Import

    func importFile(at url: URL) async {
        guard !isImporting else { return }
        isImporting = true
        importProblem = nil
        defer { isImporting = false }
        do {
            let imported = try await store.importPackage(at: url)
            show(imported.library, imported.progress)
            isLoaded = true
            if decks.isEmpty { importProblem = .noWords }
        } catch AnkiPackage.Failure.notAnki {
            importProblem = .notAnki
        } catch {
            importProblem = .unreadable
        }
    }

    // MARK: Choices

    func toggle(_ deck: SentenceLibrary.Deck) async {
        progress.decks.formSymmetricDifference([deck.name])
        words = library.words(for: progress)
        await store.save(progress)
    }

    /// Which fields of this note type are the word and its meaning. For the pickers.
    subscript(fieldsOf type: AnkiPackage.NoteType) -> WordFields {
        get { progress.fields(of: type) }
        set {
            progress.fieldChoices[type.id] = newValue
            words = library.words(for: progress)
            Task { [store, progress] in await store.save(progress) }
        }
    }

    // MARK: Rounds

    func start(level: PracticeLevel) {
        guard round == nil, canStart else { return }
        var generator = SystemRandomNumberGenerator()
        round = SentenceRound(
            words: SentencePicker.pick(from: words, progress: progress, using: &generator),
            level: level,
            service: service,
            replacement: { [weak self] used in self?.word(except: used) },
            onChecked: { [weak self] in self?.checked($0) }
        )
    }

    private func word(except used: [SentenceWord]) -> SentenceWord? {
        let ids = Set(used.map(\.id))
        var generator = SystemRandomNumberGenerator()
        return SentencePicker.pick(
            from: words.filter { !ids.contains($0.id) }, progress: progress, count: 1, using: &generator
        ).first
    }

    private func checked(_ feedback: [(word: SentenceWord, feedback: SentenceFeedback)]) {
        progress.record(feedback, at: now())
        if let left = checksLeft { checksLeft = max(left - 1, 0) }
        Task { [store, progress] in await store.save(progress) }
    }

    // MARK: Private

    private func show(_ library: SentenceLibrary, _ progress: SentenceProgress) {
        self.library = library
        self.progress = progress
        decks = library.decks
        words = library.words(for: progress)
    }
}
