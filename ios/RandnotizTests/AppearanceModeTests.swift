import Testing
import UIKit
@testable import Randnotiz

struct AppearanceModeTests {
    @Test func mapsToInterfaceStyle() {
        #expect(AppearanceMode.system.userInterfaceStyle == .unspecified)
        #expect(AppearanceMode.light.userInterfaceStyle == .light)
        #expect(AppearanceMode.dark.userInterfaceStyle == .dark)
    }

    @Test func storedValueRoundTrips() {
        for mode in AppearanceMode.allCases {
            #expect(AppearanceMode(rawValue: mode.rawValue) == mode)
        }
        #expect(AppearanceMode(rawValue: "unknown") == nil)
    }
}
