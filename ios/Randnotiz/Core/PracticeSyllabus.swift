import Foundation

/// Topics and prepositions of the Practice tab, version 1 (spec section 3.2).
/// `syllabus-v1.json` is a copy of `backend/practice/syllabus-v1.json`; a Deno test keeps them equal.
struct PracticeSyllabus: Sendable {
    struct LocalizedText: Decodable, Sendable {
        let en: String
        let de: String
        let vi: String

        subscript(language: AppLanguage) -> String {
            switch language {
            case .english: en
            case .german: de
            case .vietnamese: vi
            }
        }
    }

    private struct File: Decodable {
        struct Topic: Decodable {
            let id: PracticeTopic
            let from_level: PracticeLevel
            let name: LocalizedText
            let rules: [String]
        }

        struct Preposition: Decodable {
            let preposition: String
            let topic: PracticeTopic
            let from_level: PracticeLevel
            let gloss: LocalizedText
        }

        /// A verb or noun with its preposition.
        struct Phrase: Decodable {
            let phrase: String
            let topic: PracticeTopic
            let from_level: PracticeLevel
            let gloss: LocalizedText
        }

        let topics: [Topic]
        let prepositions: [Preposition]
        let verbs: [Phrase]
        let nouns: [Phrase]
    }

    static let shared = PracticeSyllabus(bundle: .main)

    private let topics: [PracticeTopic: File.Topic]
    private let prepositions: [File.Preposition]
    /// The phrases of the verb topics and the noun topic.
    private let phrases: [File.Phrase]

    init(data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        topics = Dictionary(file.topics.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        prepositions = file.prepositions
        phrases = file.verbs + file.nouns
    }

    /// Empty when the file is missing or broken. Topics then show their id.
    private init(bundle: Bundle) {
        if let url = bundle.url(forResource: "syllabus-v1", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let loaded = try? PracticeSyllabus(data: data) {
            self = loaded
        } else {
            assertionFailure("syllabus-v1.json is missing or invalid")
            topics = [:]
            prepositions = []
            phrases = []
        }
    }

    func name(of topic: PracticeTopic, in language: AppLanguage) -> String {
        topics[topic]?.name[language] ?? topic.rawValue
    }

    /// The journal rules that point to the topic. Empty for nouns.
    func journalRules(of topic: PracticeTopic) -> [String] {
        topics[topic]?.rules ?? []
    }

    /// The first level at which the topic can be practised.
    func firstLevel(of topic: PracticeTopic) -> PracticeLevel {
        topics[topic]?.from_level ?? .a1
    }

    /// The topics open at `level`, in their fixed order.
    func openTopics(at level: PracticeLevel) -> [PracticeTopic] {
        PracticeTopic.allCases.filter { firstLevel(of: $0) <= level }
    }

    /// What a verb or noun with its preposition means: "to wait for" for "warten auf".
    func meaning(ofPhrase phrase: String, in language: AppLanguage) -> String? {
        phrases.first { $0.phrase == phrase }?.gloss[language]
    }

    /// What a preposition means, for example "with, by (transport)".
    func gloss(of preposition: String, in language: AppLanguage) -> String? {
        prepositions.first { $0.preposition == preposition }?.gloss[language]
    }

    /// The prepositions of a case topic up to `level`. Empty for verb and noun topics.
    func prepositions(of topic: PracticeTopic, upTo level: PracticeLevel) -> [String] {
        prepositions.filter { $0.topic == topic && $0.from_level <= level }.map(\.preposition)
    }

    /// A short taste of the topic: "in, an, auf …" or "warten auf, denken an …".
    func examples(of topic: PracticeTopic, upTo level: PracticeLevel) -> String {
        let prepositions = prepositions(of: topic, upTo: level)
        let phrases = phrases.filter { $0.topic == topic && $0.from_level <= level }.map(\.phrase)
        let all = prepositions.isEmpty ? phrases : prepositions
        let shown = all.prefix(prepositions.isEmpty ? 2 : 5)
        return shown.joined(separator: ", ") + (all.count > shown.count ? " …" : "")
    }
}
