import Foundation

/// Turns an Anki field into plain text.
enum AnkiText {
    /// Longer fields are cut. A word or its meaning never needs more.
    static let maxLength = 300

    static func plain(_ field: String) -> String {
        var text = field
        if text.contains("<") {
            text = replace(#"<(style|script)\b.*?</\1>"#, in: text, with: "")
            text = replace(#"<(br|/div|/p|/li|/tr)\b[^>]*>"#, in: text, with: " ")
            text = replace(#"<[^>]*>"#, in: text, with: "")
        }
        if text.contains("[") {
            text = replace(#"\[(sound|anki):[^\]]*\]"#, in: text, with: "")
        }
        // From the inside out, because clozes can be nested.
        while text.contains("{{c") {
            let next = replace(#"\{\{c\d+::((?:(?!\{\{|\}\}|::).)*)(?:::(?:(?!\{\{|\}\}).)*)?\}\}"#, in: text, with: "$1")
            if next == text { break }
            text = next
        }
        if text.contains("&") { text = decodeEntities(text) }
        text = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(text.prefix(maxLength))
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        guard let expression = try? NSRegularExpression(
            pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return expression.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }

    private static let entities = [
        "nbsp": " ", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "amp": "&",
        "auml": "ä", "ouml": "ö", "uuml": "ü", "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "szlig": "ß",
    ]

    private static func decodeEntities(_ text: String) -> String {
        var result = ""
        var rest = text[...]
        while let start = rest.firstIndex(of: "&") {
            result += rest[..<start]
            rest = rest[start...]
            guard let end = rest.prefix(10).firstIndex(of: ";"),
                  let decoded = decode(rest[rest.index(after: start)..<end])
            else {
                result.append("&")
                rest = rest.dropFirst()
                continue
            }
            result += decoded
            rest = rest[rest.index(after: end)...]
        }
        return result + rest
    }

    private static func decode(_ name: Substring) -> String? {
        guard name.hasPrefix("#") else { return entities[String(name)] }
        let digits = name.dropFirst()
        let code = digits.lowercased().hasPrefix("x") ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
        return code.flatMap(Unicode.Scalar.init).map { String(Character($0)) }
    }
}
