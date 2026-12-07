import Foundation

/// One tracked error. Mirrors the `public.error_events` table (plan section 4.1).
struct ErrorEvent: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let userID: UUID
    let entryID: UUID
    let category: ErrorCategory
    let ruleID: String
    let entryErrorCount: Int
    let entryWordCount: Int
    let inputMethod: InputMethod
    let possibleSTTArtifact: Bool
    let transcriptEditRatio: Double?
    let promptVersion: String
    let createdAt: Date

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
}
