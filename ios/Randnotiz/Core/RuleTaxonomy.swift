import Foundation

/// The grammar rules a correction can name, version 1 (plan section 6).
/// `taxonomy-v1.json` is a copy of `backend/prompts/taxonomy-v1.json`; a Deno test keeps them equal.
struct RuleTaxonomy: Sendable {
    struct Rule: Decodable, Sendable {
        struct Name: Decodable, Sendable {
            let en: String
            let de: String
            let vi: String
        }

        let id: String
        let category: ErrorCategory
        let name: Name
    }

    private struct File: Decodable {
        let rules: [Rule]
    }

    static let shared = RuleTaxonomy(bundle: .main)

    let rules: [Rule]
    private let rulesByID: [String: Rule]

    init(data: Data) throws {
        rules = try JSONDecoder().decode(File.self, from: data).rules
        rulesByID = Dictionary(rules.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Empty when the file is missing or broken. Rules then show their id.
    private init(bundle: Bundle) {
        if let url = bundle.url(forResource: "taxonomy-v1", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let loaded = try? RuleTaxonomy(data: data) {
            self = loaded
        } else {
            assertionFailure("taxonomy-v1.json is missing or invalid")
            rules = []
            rulesByID = [:]
        }
    }

    /// The rule's name, or its id for a rule from before the taxonomy (prompt v1).
    func name(for ruleID: String, in language: AppLanguage) -> String {
        guard let name = rulesByID[ruleID]?.name else { return ruleID }
        return switch language {
        case .english: name.en
        case .german: name.de
        case .vietnamese: name.vi
        }
    }

    /// Rules like "kasus.sonstiges" collect unrelated mistakes, so they are not one repeated error.
    static func isCatchAll(_ ruleID: String) -> Bool {
        ruleID.split(separator: ".").last == "sonstiges"
    }
}
