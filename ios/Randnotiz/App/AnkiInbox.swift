import Foundation
import Observation

/// An Anki file that another app shared with Randnotiz, until the sentences screen imports it.
@MainActor
@Observable
final class AnkiInbox {
    var file: URL?

    /// Hands the file over once.
    func take() -> URL? {
        defer { file = nil }
        return file
    }
}
