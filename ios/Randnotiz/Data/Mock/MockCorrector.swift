import Foundation

/// A tiny rule-based stand-in for the AI correction. It only knows the fragments
/// listed below, which is enough to exercise every correction screen state.
enum MockCorrector {
    struct Rule: Sendable {
        let wrong: String
        let right: String
        let category: ErrorCategory
        let ruleID: String
        let explanation: String
        /// Punctuation rules can come from voice input, so they are flagged as possible STT artifacts.
        var isPunctuation = false
    }

    static let rules: [Rule] = [
        Rule(wrong: "mit meine Freundin", right: "mit meiner Freundin", category: .kasus, ruleID: "kasus.dativ.mit",
             explanation: "„mit“ always takes the dative. Feminine „meine“ becomes „meiner“."),
        Rule(wrong: "mit mein Bruder", right: "mit meinem Bruder", category: .kasus, ruleID: "kasus.dativ.mit",
             explanation: "„mit“ always takes the dative. Masculine „mein“ becomes „meinem“."),
        Rule(wrong: "habe ich ins Kino gegangen", right: "bin ich ins Kino gegangen", category: .perfektPraeteritum,
             ruleID: "perfekt.sein.bewegung", explanation: "Verbs of movement like „gehen“ form the Perfekt with „sein“."),
        Rule(wrong: "haben wir nach Hamburg gefahren", right: "sind wir nach Hamburg gefahren", category: .perfektPraeteritum,
             ruleID: "perfekt.sein.bewegung", explanation: "Verbs of movement like „fahren“ form the Perfekt with „sein“."),
        Rule(wrong: "der Mädchen", right: "das Mädchen", category: .genus, ruleID: "genus.chen.neutrum",
             explanation: "Nouns ending in -chen are always neuter: das Mädchen."),
        Rule(wrong: "weil ich bin müde", right: "weil ich müde bin", category: .nebensatz, ruleID: "nebensatz.verb.ende",
             explanation: "In a „weil“ clause the conjugated verb goes to the end."),
        Rule(wrong: "Heute ich bin", right: "Heute bin ich", category: .wortstellung, ruleID: "wortstellung.v2",
             explanation: "In a main clause the verb comes second. After „Heute“, the verb comes before the subject."),
        Rule(wrong: "Gestern ich habe", right: "Gestern habe ich", category: .wortstellung, ruleID: "wortstellung.v2",
             explanation: "In a main clause the verb comes second. After „Gestern“, the verb comes before the subject."),
        Rule(wrong: "freue mich über das Wochenende", right: "freue mich auf das Wochenende", category: .verbPraeposition,
             ruleID: "verbprep.praeposition",
             explanation: "„sich freuen auf“ is for something in the future. „sich freuen über“ is for something that already happened."),
        Rule(wrong: "Strasse", right: "Straße", category: .rechtschreibung, ruleID: "rechtschreibung.ss.eszett",
             explanation: "After a long vowel, German writes „ß“: Straße."),
        Rule(wrong: "glaube dass", right: "glaube, dass", category: .other, ruleID: "zeichensetzung.komma.dass",
             explanation: "A comma always comes before „dass“.", isPunctuation: true),
    ]

    /// Applies every matching rule once and returns the result in the wire format of schema version 1.
    static func correct(_ text: String) -> (result: CorrectionResult, punctuationRuleIDs: Set<String>) {
        var corrected = text
        var corrections: [Correction] = []
        var punctuation: Set<String> = []

        for rule in rules {
            guard let range = corrected.range(of: rule.wrong) else { continue }
            corrected.replaceSubrange(range, with: rule.right)
            corrections.append(Correction(
                category: rule.category,
                ruleID: rule.ruleID,
                original: rule.wrong,
                corrected: rule.right,
                explanation: rule.explanation
            ))
            if rule.isPunctuation { punctuation.insert(rule.ruleID) }
        }
        return (CorrectionResult(correctedText: corrected, corrections: corrections), punctuation)
    }
}
