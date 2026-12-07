import Foundation

enum InputMethod: String, Codable, Sendable {
    case typed
    case voice
}

/// A diary entry. Mirrors the `public.entries` table (plan section 4.1).
struct Entry: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let userID: UUID
    var originalText: String
    var correctedText: String?
    var inputMethod: InputMethod
    var sttEngine: String?
    var sttVersion: String?
    /// The calendar day this entry belongs to, at the start of that day in the user's timezone.
    var entryDate: Date
    let createdAt: Date
    var updatedAt: Date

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

    var wordCount: Int { WordCounter.count(originalText) }
}
