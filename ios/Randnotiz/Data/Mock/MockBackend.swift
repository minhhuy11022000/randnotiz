import Foundation

/// In-memory stand-in for Supabase and the `correct-entry` Edge Function.
/// One actor implements every data protocol so entries, corrections and
/// error events stay consistent with each other.
actor MockBackend: EntryRepository, ErrorEventRepository, CorrectionService, ProfileRepository {
    struct Options: Sendable {
        var latency: Duration = .milliseconds(900)
        var simulateSaveFailure = false
        var simulateCorrectionUnavailable = false
    }

    static let promptVersion = "mock-v1"

    private(set) var options: Options
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    private var entries: [UUID: Entry] = [:]
    private var corrections: [UUID: CorrectionOutcome] = [:]
    private var events: [ErrorEvent] = []
    private var privacyAccepted: Date?

    init(
        options: Options = Options(),
        seeded: Bool = true,
        calendar: Calendar = .current,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.options = options
        self.calendar = calendar
        self.now = now
        if seeded {
            let seed = Self.makeSeed(calendar: calendar, today: calendar.startOfDay(for: now()))
            entries = seed.entries
            corrections = seed.corrections
            events = seed.events
            privacyAccepted = calendar.date(byAdding: .day, value: -30, to: now())
        }
    }

    func setOptions(_ options: Options) {
        self.options = options
    }

    // MARK: EntryRepository

    func fetchToday() async throws -> Entry? {
        try await simulateNetwork()
        let today = calendar.startOfDay(for: now())
        return entries.values.first { $0.entryDate == today }
    }

    func save(text: String, inputMethod: InputMethod) async throws -> Entry {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw RandnotizError.emptyEntry }
        try await simulateNetwork()
        if options.simulateSaveFailure { throw RandnotizError.network }

        let timestamp = now()
        let today = calendar.startOfDay(for: timestamp)
        if var existing = entries.values.first(where: { $0.entryDate == today }) {
            existing.originalText = text
            existing.correctedText = nil
            existing.inputMethod = inputMethod
            existing.updatedAt = timestamp
            entries[existing.id] = existing
            // A new save replaces the old correction.
            corrections[existing.id] = nil
            events.removeAll { $0.entryID == existing.id }
            return existing
        }

        let entry = Entry(
            id: UUID(),
            userID: MockData.userID,
            originalText: text,
            correctedText: nil,
            inputMethod: inputMethod,
            sttEngine: inputMethod == .voice ? "apple-speech-on-device" : nil,
            sttVersion: nil,
            entryDate: today,
            createdAt: timestamp,
            updatedAt: timestamp
        )
        entries[entry.id] = entry
        return entry
    }

    func fetchRecent(limit: Int) async throws -> [Entry] {
        try await simulateNetwork(fast: true)
        return Array(entries.values.sorted { $0.entryDate > $1.entryDate }.prefix(limit))
    }

    func fetchEntries(in interval: DateInterval) async throws -> [Entry] {
        try await simulateNetwork(fast: true)
        return entries.values
            .filter { interval.start <= $0.entryDate && $0.entryDate < interval.end }
            .sorted { $0.entryDate < $1.entryDate }
    }

    // MARK: ErrorEventRepository

    func fetchEvents(since date: Date) async throws -> [ErrorEvent] {
        try await simulateNetwork(fast: true)
        return events.filter { $0.createdAt >= date }
    }

    // MARK: CorrectionService

    func requestCorrection(for entry: Entry) async -> CorrectionOutcome {
        try? await Task.sleep(for: options.latency * 2)
        let outcome = options.simulateCorrectionUnavailable ? .unavailable : Self.runCorrection(for: entry)
        corrections[entry.id] = outcome
        events.removeAll { $0.entryID == entry.id }
        if case .corrected(let result) = outcome {
            entries[entry.id]?.correctedText = result.correctedText
            events += Self.makeEvents(for: entry, result: result)
        }
        return outcome
    }

    func storedCorrection(for entryID: UUID) async -> CorrectionOutcome? {
        corrections[entryID]
    }

    // MARK: ProfileRepository

    func privacyAcceptedAt() async throws -> Date? {
        try await simulateNetwork(fast: true)
        return privacyAccepted
    }

    func acceptPrivacyNotice() async throws {
        try await simulateNetwork(fast: true)
        privacyAccepted = now()
    }

    // MARK: Private

    private func simulateNetwork(fast: Bool = false) async throws {
        try await Task.sleep(for: fast ? options.latency / 3 : options.latency)
    }

    /// Runs the mock corrector and sends its output through the same JSON
    /// validation the live client will use.
    private static func runCorrection(for entry: Entry) -> CorrectionOutcome {
        let (result, _) = MockCorrector.correct(entry.originalText)
        guard let data = try? JSONEncoder().encode(result),
              let validated = try? CorrectionResponseValidator.validate(data)
        else { return .unavailable }
        return .corrected(validated)
    }

    private static func makeEvents(for entry: Entry, result: CorrectionResult) -> [ErrorEvent] {
        let punctuationRules = MockCorrector.correct(entry.originalText).punctuationRuleIDs
        return result.corrections.map { correction in
            ErrorEvent(
                id: UUID(),
                userID: entry.userID,
                entryID: entry.id,
                category: correction.category,
                ruleID: correction.ruleID,
                entryErrorCount: result.corrections.count,
                entryWordCount: entry.wordCount,
                inputMethod: entry.inputMethod,
                possibleSTTArtifact: entry.inputMethod == .voice && punctuationRules.contains(correction.ruleID),
                transcriptEditRatio: nil,
                promptVersion: promptVersion,
                createdAt: entry.updatedAt
            )
        }
    }

    private static func makeSeed(
        calendar: Calendar,
        today: Date
    ) -> (entries: [UUID: Entry], corrections: [UUID: CorrectionOutcome], events: [ErrorEvent]) {
        var entries: [UUID: Entry] = [:]
        var corrections: [UUID: CorrectionOutcome] = [:]
        var events: [ErrorEvent] = []

        for offset in 1...MockData.seededDays where !MockData.skippedOffsets.contains(offset) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let written = calendar.date(byAdding: .hour, value: 20, to: day)
            else { continue }

            let isVoice = MockData.isVoice(offset: offset)
            var entry = Entry(
                id: UUID(),
                userID: MockData.userID,
                originalText: MockData.text(forOffset: offset),
                correctedText: nil,
                inputMethod: isVoice ? .voice : .typed,
                sttEngine: isVoice ? "apple-speech-on-device" : nil,
                sttVersion: isVoice ? "iOS 27.2" : nil,
                entryDate: day,
                createdAt: written,
                updatedAt: written
            )
            let outcome = MockData.unavailableOffsets.contains(offset) ? .unavailable : runCorrection(for: entry)
            if case .corrected(let result) = outcome {
                entry.correctedText = result.correctedText
                events += makeEvents(for: entry, result: result)
            }
            entries[entry.id] = entry
            corrections[entry.id] = outcome
        }
        return (entries, corrections, events)
    }
}
