import Testing
import UIKit
@testable import Randnotiz

/// A missing or misnamed font does not crash: SwiftUI silently falls back to
/// the system font. These tests catch that.
struct ThemeFontTests {
    @Test(arguments: [
        "SourceSerif4Roman-SemiBold",
        "SourceSans3-Regular",
        "SourceSans3-Medium",
        "SourceSans3-SemiBold",
    ])
    func bundledFontIsRegistered(postScriptName: String) {
        #expect(UIFont(name: postScriptName, size: 16) != nil)
    }
}
