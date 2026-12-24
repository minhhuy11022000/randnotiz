import Foundation

/// Practice answers that have not reached the server yet, kept in a small file so they
/// survive a restart (spec section 4.4).
actor PendingAnswerStore {
    static let standard = PendingAnswerStore(
        file: URL.applicationSupportDirectory.appending(path: "practice-pending-answers.json")
    )

    private let file: URL
    private var answers: [PracticeAnswer]

    init(file: URL) {
        self.file = file
        answers = (try? JSONDecoder().decode([PracticeAnswer].self, from: Data(contentsOf: file))) ?? []
    }

    var all: [PracticeAnswer] { answers }

    func add(_ answer: PracticeAnswer) {
        guard !answers.contains(where: { $0.id == answer.id }) else { return }
        answers.append(answer)
        write()
    }

    func remove(_ ids: Set<UUID>) {
        answers.removeAll { ids.contains($0.id) }
        write()
    }

    /// Called on sign-out, so answers never reach another account.
    func clear() {
        answers = []
        write()
    }

    private func write() {
        if answers.isEmpty {
            try? FileManager.default.removeItem(at: file)
            return
        }
        // Without the file the answers still wait in memory until the app closes.
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(answers).write(to: file, options: .atomic)
    }
}

/// Sends answers to the server, now or when the connection is back.
actor PracticeAnswerSync {
    private let repository: any PracticeRepository
    private let store: PendingAnswerStore
    private var isSending = false

    init(repository: any PracticeRepository, store: PendingAnswerStore) {
        self.repository = repository
        self.store = store
    }

    /// Stores the answer first, so it is safe even if the app closes while sending.
    func submit(_ answer: PracticeAnswer) async {
        await store.add(answer)
        await sendPending()
    }

    /// Whether answers still wait on this device.
    var hasPending: Bool {
        get async { await !store.all.isEmpty }
    }

    /// Sends everything that waits. Returns whether nothing is left.
    @discardableResult
    func sendPending() async -> Bool {
        // The running call also picks up answers added in the meantime.
        guard !isSending else { return false }
        isSending = true
        defer { isSending = false }
        while true {
            let waiting = await store.all
            if waiting.isEmpty { return true }
            do {
                try await repository.saveAnswers(waiting)
            } catch {
                return false
            }
            await store.remove(Set(waiting.map(\.id)))
        }
    }
}
