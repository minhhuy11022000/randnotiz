import Foundation

/// Web links the app opens. Values come from Info.plist, filled from ios/Config/*.xcconfig.
enum AppLinks {
    /// The full privacy policy, linked from the privacy notice (A3).
    /// `nil` until `PRIVACY_POLICY_URL` is set; the link is hidden then.
    static let privacyPolicy: URL? = url(forInfoKey: "PRIVACY_POLICY_URL")

    static func url(forInfoKey key: String, in info: [String: Any]? = Bundle.main.infoDictionary) -> URL? {
        guard let value = (info?[key] as? String)?.trimmingCharacters(in: .whitespaces),
              let url = URL(string: value),
              url.scheme == "https",
              url.host() != nil
        else { return nil }
        return url
    }
}
