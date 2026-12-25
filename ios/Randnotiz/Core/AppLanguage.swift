import Foundation

/// The interface language, picked in Settings and kept in `UserDefaults`.
///
/// The app root sets `\.locale` to `locale`, so every SwiftUI `Text`, `Label`,
/// `Button` and so on looks its string up in this language, and switching applies
/// at once without a restart. Plain `String`s shown outside SwiftUI's lookup go
/// through `localized(_:)`.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case german = "de"
    case vietnamese = "vi"

    /// The `UserDefaults` / `@AppStorage` key.
    static let storageKey = "appLanguage"

    var id: String { rawValue }

    /// The language's own name. It stays the same in every interface language,
    /// so people can find theirs.
    var nativeName: String {
        switch self {
        case .english: "English"
        case .german: "Deutsch"
        case .vietnamese: "Tiếng Việt"
        }
    }

    var locale: Locale { Locale(identifier: rawValue) }

    /// The language before the user picks one: the first of the device's preferred
    /// languages that the app has, else English.
    static func deviceDefault(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for identifier in preferredLanguages {
            let code = Locale(identifier: identifier).language.languageCode?.identifier
            if let language = allCases.first(where: { $0.rawValue == code }) {
                return language
            }
        }
        return .english
    }

    /// The language stored in Settings, or the device default.
    static func current(in defaults: UserDefaults = .standard) -> AppLanguage {
        defaults.string(forKey: storageKey).flatMap(AppLanguage.init(rawValue:)) ?? deviceDefault()
    }

    /// Looks `key` up in this language's strings, falling back to the key itself,
    /// which is the English text.
    func localized(_ key: String) -> String {
        guard let path = Bundle.main.path(forResource: rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }
}
