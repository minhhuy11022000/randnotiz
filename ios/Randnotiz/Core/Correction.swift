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

/// The validated response of the correction service.
struct CorrectionResult: Codable, Hashable, Sendable {
    let correctedText: String
    let corrections: [Correction]

    enum CodingKeys: String, CodingKey {
        case correctedText = "corrected_text"
        case corrections
    }
}

/// What the client shows after asking for a correction.
enum CorrectionOutcome: Hashable, Sendable {
    case corrected(CorrectionResult)
    /// The AI call failed or returned an invalid response. The entry is still saved.
    case unavailable
}
