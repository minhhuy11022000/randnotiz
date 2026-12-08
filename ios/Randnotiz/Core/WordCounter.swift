import Foundation

enum WordCounter {
    /// Counts words using the system's word boundaries, so umlauts, ß and
    /// punctuation are handled correctly.
    static func count(_ text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            count += 1
        }
        return count
    }
}
