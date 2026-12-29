import Foundation

/// In-memory stand-in for Supabase and the `correct-entry` Edge Function.
/// One actor implements every data protocol so entries, corrections and
/// error events stay consistent with each other.
actor MockBackend: EntryRepository, ErrorEventRepository, CorrectionService, ProfileRepository, PracticeRepository {
    struct Options: Sendable {
        var latency: Duration = .milliseconds(900)
        var simulateSaveFailure = false
        var simulateCorrectionUnavailable = false
        /// Every practice call fails, as without a connection.
        var simulatePracticeOffline = false
        /// The question bank is empty.
        var simulateNoPracticeQuestions = false
    }

    static let promptVersion = "mock-v1"

    private(set) var options: Options
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    private var entries: [UUID: Entry] = [:]
    private var corrections: [UUID: CorrectionOutcome] = [:]
    private var events: [ErrorEvent] = []
    /// Corrections made per day, as in `correction_turns` on the server.
    private var correctionsMade: [Date: Int] = [:]
    private var privacyAccepted: Date?
    private var level: PracticeLevel?
    private var reminder: ReminderTime?
    private(set) var practiceAnswers: [PracticeAnswer]
    private(set) var practiceReports: [PracticeReport] = []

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
            practiceAnswers = MockPracticeData.seededAnswers(now: now())
            privacyAccepted = calendar.date(byAdding: .day, value: -30, to: now())
        } else {
            practiceAnswers = []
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
            existing.inputMethod = inputMethod
            existing.updatedAt = timestamp
            // The correction and its events stay until a new correction replaces them.
            entries[existing.id] = existing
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

    func fetchEntryDays() async throws -> [Date] {
        try await simulateNetwork(fast: true)
        return entries.values.map(\.entryDate).sorted(by: >)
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
        // Like the server: two a day, and a text that is already corrected costs nothing.
        let made = correctionsMade[entry.entryDate, default: 0]
        if made >= 2 { return .limitReached }
        if made > 0, case .corrected(let stored) = corrections[entry.id], !stored.isOutdated(for: entry) {
            return .limitReached
        }
        let outcome = options.simulateCorrectionUnavailable ? .unavailable : Self.runCorrection(for: entry)
        // Like the server, stores nothing and keeps the turn when the correction failed.
        if case .corrected(var result) = outcome {
            result.sourceText = entry.originalText
            corrections[entry.id] = .corrected(result)
            correctionsMade[entry.entryDate] = made + 1
            entries[entry.id]?.correctedText = result.correctedText
            events.removeAll { $0.entryID == entry.id }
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

    func reminderTime() async throws -> ReminderTime? {
        try await simulateNetwork(fast: true)
        return reminder
    }

    func setReminderTime(_ time: ReminderTime?) async throws {
        try await simulateNetwork(fast: true)
        reminder = time
    }

    // MARK: PracticeRepository

    func practiceLevel() async throws -> PracticeLevel? {
        try await simulatePracticeNetwork()
        return level
    }

    func setPracticeLevel(_ level: PracticeLevel) async throws {
        try await simulatePracticeNetwork()
        self.level = level
    }

    func practiceOverview() async throws -> [PracticeTopicStats] {
        try await simulatePracticeNetwork()
        let since = now().addingTimeInterval(-30 * 86_400)
        let reported = Set(practiceReports.map(\.questionID))
        let topics = Dictionary(uniqueKeysWithValues: MockPracticeData.questions.map { ($0.id, $0.topic) })
        return PracticeTopic.allCases.map { topic in
            let mistakes = events.filter {
                $0.createdAt >= since && !$0.possibleSTTArtifact
                    && MockPracticeData.journalRules[topic, default: []].contains($0.ruleID)
            }
            let answers = practiceAnswers
                .filter { !$0.isRetry && !reported.contains($0.questionID) && topics[$0.questionID] == topic }
                .suffix(20)
            return PracticeTopicStats(
                topic: topic,
                journalEntries: Set(mistakes.map(\.entryID)).count,
                lastJournalMistake: mistakes.map(\.createdAt).max(),
                answered: answers.count,
                correct: answers.count { $0.prepositionCorrect && $0.determinerCorrect }
            )
        }
    }

    func practiceResults(since date: Date) async throws -> [PracticeResult] {
        try await simulatePracticeNetwork()
        let reported = Set(practiceReports.map(\.questionID))
        let questions = Dictionary(uniqueKeysWithValues: MockPracticeData.questions.map { ($0.id, $0) })
        return practiceAnswers
            .filter { $0.answeredAt >= date && !reported.contains($0.questionID) }
            .sorted { $0.answeredAt < $1.answeredAt }
            .compactMap { answer in
                questions[answer.questionID].map { question in
                    PracticeResult(
                        id: answer.id,
                        questionID: question.id,
                        topic: question.topic,
                        preposition: question.preposition,
                        verbPhrase: question.verbPhrase,
                        chosenPreposition: answer.chosenPreposition,
                        chosenDeterminer: answer.chosenDeterminer,
                        isCorrect: answer.prepositionCorrect && answer.determinerCorrect,
                        isRetry: answer.isRetry,
                        answeredAt: answer.answeredAt
                    )
                }
            }
    }

    func practiceQuestions(ids: [UUID]) async throws -> [PracticeQuestion] {
        try await simulatePracticeNetwork()
        return MockPracticeData.questions.filter { ids.contains($0.id) }
    }

    /// Simpler than `get_practice_round`: missed questions first, then the rest at random.
    func loadRound(_ choice: PracticeChoice, level: PracticeLevel) async throws -> [PracticeQuestion] {
        try await simulatePracticeNetwork()
        if options.simulateNoPracticeQuestions { return [] }
        let reported = Set(practiceReports.map(\.questionID))
        let lastAnswers = Dictionary(practiceAnswers.map { ($0.questionID, $0) }, uniquingKeysWith: { _, last in last })
        func isMissed(_ question: PracticeQuestion) -> Bool {
            lastAnswers[question.id].map { !($0.prepositionCorrect && $0.determinerCorrect) } ?? false
        }
        let open = MockPracticeData.questions.filter {
            $0.level <= level && !reported.contains($0.id) && (choice == .mixed || choice == .topic($0.topic))
        }
        return Array((open.filter(isMissed) + open.filter { !isMissed($0) }.shuffled()).prefix(10))
    }

    func saveAnswers(_ answers: [PracticeAnswer]) async throws {
        try await simulatePracticeNetwork()
        for answer in answers where !practiceAnswers.contains(where: { $0.id == answer.id }) {
            practiceAnswers.append(answer)
        }
    }

    func report(_ report: PracticeReport) async throws {
        try await simulatePracticeNetwork()
        practiceReports.append(report)
    }

    private func simulatePracticeNetwork() async throws {
        try await simulateNetwork(fast: true)
        if options.simulatePracticeOffline { throw RandnotizError.network }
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
