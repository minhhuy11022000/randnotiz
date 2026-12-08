import Foundation

enum RandnotizError: LocalizedError, Equatable {
    case network
    case emptyEntry
    case notFound

    var errorDescription: String? {
        switch self {
        case .network:
            "Couldn't save right now. Your text is still here, try again in a moment."
        case .emptyEntry:
            "Write at least one word before saving."
        case .notFound:
            "This entry couldn't be found."
        }
    }
}
