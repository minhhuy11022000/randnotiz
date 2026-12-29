import Foundation

/// Entries for the signed-in user (plan section 5.1).
/// Writes go to the server first. If a write fails, the caller keeps the text on screen.
protocol EntryRepository: Sendable {
    func fetchToday() async throws -> Entry?
    /// Creates or replaces today's entry. There is one entry per day.
    func save(text: String, inputMethod: InputMethod) async throws -> Entry
    func fetchRecent(limit: Int) async throws -> [Entry]
    /// The days with an entry, newest first, without the texts. For the streak.
    func fetchEntryDays() async throws -> [Date]
    /// Entries whose `entryDate` falls in `interval`, oldest first.
    func fetchEntries(in interval: DateInterval) async throws -> [Entry]
}

/// Error events for the signed-in user (plan section 6).
protocol ErrorEventRepository: Sendable {
    func fetchEvents(since date: Date) async throws -> [ErrorEvent]
}

/// The signed-in user's row in `profiles` (plan section 4.4).
protocol ProfileRepository: Sendable {
    /// When the user accepted the privacy notice (A3), or `nil` if they have not yet.
    func privacyAcceptedAt() async throws -> Date?
    /// Records that the user accepted the privacy notice, with the current time.
    func acceptPrivacyNotice() async throws
    /// The time of the daily reminder, or `nil` when it is off.
    func reminderTime() async throws -> ReminderTime?
    func setReminderTime(_ time: ReminderTime?) async throws
}

/// The Practice tab (docs/plans/2-practice-tab-spec.md).
protocol PracticeRepository: Sendable {
    /// The level the user picked, or `nil` before the first visit.
    func practiceLevel() async throws -> PracticeLevel?
    func setPracticeLevel(_ level: PracticeLevel) async throws
    /// Journal mistakes and scores, one element per topic.
    func practiceOverview() async throws -> [PracticeTopicStats]
    /// Answers since `date`, oldest first, without questions the user has reported.
    func practiceResults(since date: Date) async throws -> [PracticeResult]
    /// The questions with these ids, in any order. Retired ones are missing.
    func practiceQuestions(ids: [UUID]) async throws -> [PracticeQuestion]
    /// Up to 10 questions. Empty when the bank has none left for the user.
    func loadRound(_ choice: PracticeChoice, level: PracticeLevel) async throws -> [PracticeQuestion]
    /// Saving an answer again does nothing, so a failed call can be repeated.
    func saveAnswers(_ answers: [PracticeAnswer]) async throws
    func report(_ report: PracticeReport) async throws
}
