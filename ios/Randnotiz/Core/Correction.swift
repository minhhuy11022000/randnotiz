import Foundation

/// Error categories from the correction output schema, version 1 (plan section 5.3).
enum ErrorCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case kasus = "Kasus"
    case genus = "Genus"
    case verbPraeposition = "Verb-Präposition"
    case wortstellung = "Wortstellung"
    case nebensatz = "Nebensatz"
    case perfektPraeteritum = "Perfekt-Präteritum"
    case rechtschreibung = "Rechtschreibung"
    case other

    var id: String { rawValue }

    var displayName: String {
        self == .other ? "Other" : rawValue
    }
}

/// One correction inside an entry.
struct Correction: Identifiable, Codable, Hashable, Sendable {
    var id: String { "\(ruleID)|\(original)|\(corrected)" }

    let category: ErrorCategory
    let ruleID: String
    let original: String
    let corrected: String
    let explanation: String

    enum CodingKeys: String, CodingKey {
        case category
        case ruleID = "rule_id"
        case original
        case corrected
        case explanation
    }
}

/// Identical corrections of one entry, shown as a single card.
struct CorrectionGroup: Identifiable, Hashable, Sendable {
    var id: String { correction.id }

    let correction: Correction
    var count: Int

    /// Groups corrections with the same id, in the order they first appear.
    static func grouping(_ corrections: [Correction]) -> [CorrectionGroup] {
        var groups: [CorrectionGroup] = []
        for correction in corrections {
            if let index = groups.firstIndex(where: { $0.id == correction.id }) {
                groups[index].count += 1
            } else {
                groups.append(CorrectionGroup(correction: correction, count: 1))
            }
        }
        return groups
    }
}

/// The validated response of the correction service.
struct CorrectionResult: Codable, Hashable, Sendable {
    let correctedText: String
    let corrections: [Correction]
    /// The text this correction was made for, when it was read back from storage.
    /// `nil` for a new correction, which belongs to the current text. Not in the AI response.
    var sourceText: String?

    enum CodingKeys: String, CodingKey {
        case correctedText = "corrected_text"
        case corrections
    }

    /// Whether the entry was edited after this correction. It stays until a new one replaces it.
    func isOutdated(for entry: Entry) -> Bool {
        sourceText.map { $0 != entry.originalText } ?? false
    }
}

/// What the client shows after asking for a correction.
enum CorrectionOutcome: Hashable, Sendable {
    case corrected(CorrectionResult)
    /// The AI call failed or returned an invalid response. The entry is still saved.
    case unavailable
    /// The server won't correct again: the day's two corrections were made, or this text has one.
    case limitReached
}
