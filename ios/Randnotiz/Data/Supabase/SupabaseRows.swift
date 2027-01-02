import Foundation

/// Converts between Postgres values and the app's `Date`s.
///
/// `entry_date` is a Postgres `date` ("2026-12-10") with no time zone. It means the
/// calendar day in the user's time zone, so it is converted with the user's calendar,
/// never through UTC. Otherwise an entry written at 6:00 in Vietnam would land on the
/// previous day.
enum PostgresDates {
    static func dayString(from date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The start of that day in `calendar`'s time zone.
    static func day(from string: String, calendar: Calendar) -> Date? {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Parses `timestamptz` as PostgREST returns it, for example
    /// "2026-12-10T15:50:56.386451+00:00" or "2026-12-10T15:50:56+00:00".
    static func timestamp(from string: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: string) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: string)
    }

    static func timestampString(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}

/// A row of `public.entries` as PostgREST returns it. Dates stay strings here,
/// so their conversion is explicit and tested.
struct EntryRow: Decodable, Sendable {
    let id: UUID
    let userID: UUID
    let originalText: String
    let correctedText: String?
    let inputMethod: InputMethod
    let sttEngine: String?
    let sttVersion: String?
    let entryDate: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case originalText = "original_text"
        case correctedText = "corrected_text"
        case inputMethod = "input_method"
        case sttEngine = "stt_engine"
        case sttVersion = "stt_version"
        case entryDate = "entry_date"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    func entry(calendar: Calendar) throws -> Entry {
        guard let day = PostgresDates.day(from: entryDate, calendar: calendar),
              let created = PostgresDates.timestamp(from: createdAt),
              let updated = PostgresDates.timestamp(from: updatedAt)
        else { throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid date in entries row")) }
        return Entry(
            id: id,
            userID: userID,
            originalText: originalText,
            correctedText: correctedText,
            inputMethod: inputMethod,
            sttEngine: sttEngine,
            sttVersion: sttVersion,
            entryDate: day,
            createdAt: created,
            updatedAt: updated
        )
    }
}

/// Only the day of an entry, for the streak.
struct EntryDayRow: Decodable, Sendable {
    let entryDate: String

    enum CodingKeys: String, CodingKey {
        case entryDate = "entry_date"
    }
}

/// The body of the upsert that creates or replaces today's entry. It leaves the stored
/// correction out, so an edit keeps it until a new one replaces it: corrections are limited per day.
struct EntryUpsert: Encodable, Sendable {
    let userID: UUID
    let originalText: String
    let inputMethod: InputMethod
    let sttEngine: String?
    let entryDate: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case originalText = "original_text"
        case inputMethod = "input_method"
        case sttEngine = "stt_engine"
        case entryDate = "entry_date"
        case updatedAt = "updated_at"
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userID, forKey: .userID)
        try container.encode(originalText, forKey: .originalText)
        try container.encode(inputMethod, forKey: .inputMethod)
        try container.encode(sttEngine, forKey: .sttEngine)
        try container.encode(entryDate, forKey: .entryDate)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

/// A row of `public.error_events`.
struct ErrorEventRow: Decodable, Sendable {
    let id: UUID
    let userID: UUID
    let entryID: UUID
    let category: String
    let ruleID: String
    let entryErrorCount: Int
    let entryWordCount: Int
    let inputMethod: InputMethod
    let possibleSTTArtifact: Bool
    let transcriptEditRatio: Double?
    let promptVersion: String
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case entryID = "entry_id"
        case category
        case ruleID = "rule_id"
        case entryErrorCount = "entry_error_count"
        case entryWordCount = "entry_word_count"
        case inputMethod = "input_method"
        case possibleSTTArtifact = "possible_stt_artifact"
        case transcriptEditRatio = "transcript_edit_ratio"
        case promptVersion = "prompt_version"
        case createdAt = "created_at"
    }

    func event() throws -> ErrorEvent {
        guard let created = PostgresDates.timestamp(from: createdAt) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid created_at in error_events row"))
        }
        return ErrorEvent(
            id: id,
            userID: userID,
            entryID: entryID,
            // A category added on the server before the app knows it still shows, as "Other".
            category: ErrorCategory(rawValue: category) ?? .other,
            ruleID: ruleID,
            entryErrorCount: entryErrorCount,
            entryWordCount: entryWordCount,
            inputMethod: inputMethod,
            possibleSTTArtifact: possibleSTTArtifact,
            transcriptEditRatio: transcriptEditRatio,
            promptVersion: promptVersion,
            createdAt: created
        )
    }
}

/// The privacy column of `public.profiles`.
struct ProfilePrivacyRow: Decodable, Sendable {
    let privacyAcceptedAt: String?

    enum CodingKeys: String, CodingKey {
        case privacyAcceptedAt = "privacy_accepted_at"
    }

    func acceptedAt() throws -> Date? {
        guard let privacyAcceptedAt else { return nil }
        guard let date = PostgresDates.timestamp(from: privacyAcceptedAt) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid privacy_accepted_at in profiles row"))
        }
        return date
    }
}

/// The body of the upsert that records privacy notice acceptance. Only these two
/// columns are sent, so on conflict the other profile columns keep their values.
struct ProfilePrivacyUpsert: Encodable, Sendable {
    let userID: UUID
    let privacyAcceptedAt: String

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case privacyAcceptedAt = "privacy_accepted_at"
    }
}

struct ProfileReminderRow: Decodable, Sendable {
    let reminderTime: String?

    enum CodingKeys: String, CodingKey {
        case reminderTime = "reminder_time"
    }
}

struct ProfileReminderUpsert: Encodable, Sendable {
    let userID: UUID
    let reminderTime: String?

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case reminderTime = "reminder_time"
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userID, forKey: .userID)
        // `encode`, not `encodeIfPresent`: turning the reminder off has to send null.
        try container.encode(reminderTime, forKey: .reminderTime)
    }
}

// MARK: - Practice

struct ProfilePracticeLevelRow: Decodable, Sendable {
    let practiceLevel: PracticeLevel?

    enum CodingKeys: String, CodingKey {
        case practiceLevel = "practice_level"
    }
}

/// Only these two columns are sent, so the other profile columns keep their values.
struct ProfilePracticeLevelUpsert: Encodable, Sendable {
    let userID: UUID
    let practiceLevel: PracticeLevel

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case practiceLevel = "practice_level"
    }
}

/// The arguments of `get_practice_round`.
struct PracticeRoundRequest: Encodable, Sendable {
    let topic: String
    let level: PracticeLevel

    enum CodingKeys: String, CodingKey {
        case topic = "p_topic"
        case level = "p_level"
    }
}

/// A row of `get_practice_overview()`.
struct PracticeOverviewRow: Decodable, Sendable {
    let topic: String
    let journalEntries: Int
    let lastJournalAt: String?
    let answered: Int
    let correct: Int

    enum CodingKeys: String, CodingKey {
        case topic, answered, correct
        case journalEntries = "journal_entries"
        case lastJournalAt = "last_journal_at"
    }

    /// `nil` for a topic added on the server before the app knows it.
    func stats() throws -> PracticeTopicStats? {
        guard let topic = PracticeTopic(rawValue: topic) else { return nil }
        let last = lastJournalAt.map(PostgresDates.timestamp)
        if case .some(.none) = last {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid last_journal_at"))
        }
        return PracticeTopicStats(
            topic: topic,
            journalEntries: journalEntries,
            lastJournalMistake: last ?? nil,
            answered: answered,
            correct: correct
        )
    }
}

/// A row of `public.practice_answers` with the facts of its question.
struct PracticeResultRow: Decodable, Sendable {
    struct Question: Decodable, Sendable {
        let topic: String
        let preposition: String
        let verbPhrase: String?

        enum CodingKeys: String, CodingKey {
            case topic, preposition
            case verbPhrase = "verb_phrase"
        }
    }

    static let columns = "id,question_id,chosen_preposition,chosen_determiner,preposition_correct,determiner_correct,"
        + "is_retry,answered_at,question:practice_questions(topic,preposition,verb_phrase)"

    let id: UUID
    let questionID: UUID
    let chosenPreposition: String
    let chosenDeterminer: String
    let prepositionCorrect: Bool
    let determinerCorrect: Bool
    let isRetry: Bool
    let answeredAt: String
    /// `nil` for a retired question, which row level security hides.
    let question: Question?

    enum CodingKeys: String, CodingKey {
        case id, question
        case questionID = "question_id"
        case chosenPreposition = "chosen_preposition"
        case chosenDeterminer = "chosen_determiner"
        case prepositionCorrect = "preposition_correct"
        case determinerCorrect = "determiner_correct"
        case isRetry = "is_retry"
        case answeredAt = "answered_at"
    }

    /// `nil` for a retired question, or a topic the app does not know yet.
    func result() throws -> PracticeResult? {
        guard let date = PostgresDates.timestamp(from: answeredAt) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid answered_at"))
        }
        guard let question, let topic = PracticeTopic(rawValue: question.topic) else { return nil }
        return PracticeResult(
            id: id,
            questionID: questionID,
            topic: topic,
            preposition: question.preposition,
            verbPhrase: question.verbPhrase,
            chosenPreposition: chosenPreposition,
            chosenDeterminer: chosenDeterminer,
            isCorrect: prepositionCorrect && determinerCorrect,
            isRetry: isRetry,
            answeredAt: date
        )
    }
}

/// The question of a report.
struct PracticeReportedQuestionRow: Decodable, Sendable {
    let questionID: UUID

    enum CodingKeys: String, CodingKey {
        case questionID = "question_id"
    }
}

/// A row for `public.practice_answers`.
struct PracticeAnswerInsert: Encodable, Sendable {
    let userID: UUID
    let answer: PracticeAnswer

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case questionID = "question_id"
        case roundID = "round_id"
        case chosenPreposition = "chosen_preposition"
        case chosenDeterminer = "chosen_determiner"
        case prepositionCorrect = "preposition_correct"
        case determinerCorrect = "determiner_correct"
        case isRetry = "is_retry"
        case answeredAt = "answered_at"
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(answer.id, forKey: .id)
        try container.encode(userID, forKey: .userID)
        try container.encode(answer.questionID, forKey: .questionID)
        try container.encode(answer.roundID, forKey: .roundID)
        try container.encode(answer.chosenPreposition, forKey: .chosenPreposition)
        try container.encode(answer.chosenDeterminer, forKey: .chosenDeterminer)
        try container.encode(answer.prepositionCorrect, forKey: .prepositionCorrect)
        try container.encode(answer.determinerCorrect, forKey: .determinerCorrect)
        try container.encode(answer.isRetry, forKey: .isRetry)
        try container.encode(PostgresDates.timestampString(from: answer.answeredAt), forKey: .answeredAt)
    }
}

/// A row for `public.practice_question_reports`.
struct PracticeReportInsert: Encodable, Sendable {
    let userID: UUID
    let questionID: UUID
    let reason: String
    let comment: String?

    init(userID: UUID, report: PracticeReport) {
        self.userID = userID
        questionID = report.questionID
        reason = report.reason.rawValue
        comment = report.trimmedComment.isEmpty ? nil : report.trimmedComment
    }

    enum CodingKeys: String, CodingKey {
        case reason, comment
        case userID = "user_id"
        case questionID = "question_id"
    }
}

/// The time of the last sync in `public.anki_syncs`.
struct AnkiSyncVersionRow: Decodable, Sendable {
    let syncedAt: String

    enum CodingKeys: String, CodingKey {
        case syncedAt = "synced_at"
    }
}

/// A row of `public.anki_syncs`. `library` has the same shape as `SentenceLibrary`.
struct AnkiSyncRow: Decodable, Sendable {
    let syncedAt: String
    let library: SentenceLibrary

    enum CodingKeys: String, CodingKey {
        case syncedAt = "synced_at"
        case library
    }
}
