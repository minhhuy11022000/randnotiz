import Foundation
import Testing
@testable import Randnotiz

struct AppLanguageTests {
    @Test func storedValueRoundTrips() {
        for language in AppLanguage.allCases {
            #expect(AppLanguage(rawValue: language.rawValue) == language)
        }
        #expect(AppLanguage(rawValue: "fr") == nil)
    }

    @Test func defaultsToFirstSupportedDeviceLanguage() {
        #expect(AppLanguage.deviceDefault(preferredLanguages: ["de-AT", "en-US"]) == .german)
        #expect(AppLanguage.deviceDefault(preferredLanguages: ["fr-FR", "de-DE"]) == .german)
        #expect(AppLanguage.deviceDefault(preferredLanguages: ["en-GB", "de-DE"]) == .english)
        #expect(AppLanguage.deviceDefault(preferredLanguages: ["fr-FR", "ja-JP"]) == .english)
        #expect(AppLanguage.deviceDefault(preferredLanguages: ["vi-VN", "de-DE"]) == .vietnamese)
        #expect(AppLanguage.deviceDefault(preferredLanguages: []) == .english)
    }

    @Test func currentReadsTheStoredChoice() throws {
        let suite = "AppLanguageTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("de", forKey: AppLanguage.storageKey)
        #expect(AppLanguage.current(in: defaults) == .german)
        defaults.set("en", forKey: AppLanguage.storageKey)
        #expect(AppLanguage.current(in: defaults) == .english)
    }

    @Test func looksUpStringsInTheChosenLanguage() {
        #expect(AppLanguage.german.localized("Settings") == "Einstellungen")
        #expect(AppLanguage.german.localized("Other") == "Sonstiges")
        #expect(AppLanguage.english.localized("Settings") == "Settings")
        #expect(AppLanguage.vietnamese.localized("Settings") == "Cài đặt")
        #expect(AppLanguage.vietnamese.localized("Other") == "Khác")
        #expect(AppLanguage.german.localized("No such key") == "No such key")
    }
}
