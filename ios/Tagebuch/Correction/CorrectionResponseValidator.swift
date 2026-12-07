import Foundation

/// Validates a correction response against output schema version 1.
enum CorrectionResponseValidator {
    enum ValidationError: Error, Equatable {
        case malformedJSON
        case emptyCorrectedText
        case emptyField(index: Int)
    }

    static func validate(_ data: Data) throws(ValidationError) -> CorrectionResult {
        let result: CorrectionResult
        do {
            // Decoding fails on unknown categories, which counts as an invalid response.
            result = try JSONDecoder().decode(CorrectionResult.self, from: data)
        } catch {
            throw .malformedJSON
        }

        guard !result.correctedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw .emptyCorrectedText
        }
        for (index, correction) in result.corrections.enumerated() {
            let fields = [correction.ruleID, correction.original, correction.corrected, correction.explanation]
            if fields.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                throw .emptyField(index: index)
            }
        }
        return result
    }
}
