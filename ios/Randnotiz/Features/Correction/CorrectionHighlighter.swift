import SwiftUI

enum CorrectionHighlighter {
    /// Corrected text with each corrected fragment highlighted in soft yellow.
    /// Fragments are matched in order, each search starting after the previous match,
    /// so a repeated word is highlighted where the correction actually is.
    static func highlighted(_ result: CorrectionResult) -> AttributedString {
        var attributed = AttributedString(result.correctedText)
        var searchStart = attributed.startIndex
        for correction in result.corrections {
            guard let range = attributed[searchStart...].range(of: correction.corrected) else { continue }
            attributed[range].backgroundColor = Theme.Colors.highlight
            attributed[range].foregroundColor = Theme.Colors.primaryText
            searchStart = range.upperBound
        }
        return attributed
    }
}
