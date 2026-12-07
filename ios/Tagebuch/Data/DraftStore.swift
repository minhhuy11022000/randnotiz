import Foundation

/// Keeps unsaved Today text across app restarts. Cleared on save (plan section 5.2).
struct DraftStore {
    struct Draft: Codable, Equatable {
        var text: String
        var inputMethod: InputMethod
    }

    private let defaults: UserDefaults
    private let key = "today.draft"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> Draft? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Draft.self, from: data)
    }

    func save(_ draft: Draft) {
        if draft.text.isEmpty {
            clear()
        } else if let data = try? JSONEncoder().encode(draft) {
            defaults.set(data, forKey: key)
        }
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
