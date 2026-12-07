import Foundation

/// `transcript_edit_ratio` from plan section 8: characters changed between the raw
/// transcript and the saved text, divided by the raw length. Only this number is stored.
enum TranscriptEditRatio {
    static func compute(rawTranscript: String, savedText: String) -> Double {
        let raw = Array(rawTranscript)
        let saved = Array(savedText)
        guard !raw.isEmpty else { return saved.isEmpty ? 0 : 1 }
        return Double(levenshtein(raw, saved)) / Double(raw.count)
    }

    /// Edit distance with two rolling rows, O(n * m) time, O(m) memory.
    private static func levenshtein(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
