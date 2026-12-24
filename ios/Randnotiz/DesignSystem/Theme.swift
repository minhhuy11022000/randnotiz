import SwiftUI
import UIKit

/// Design tokens from the Stitch design systems "Randnotiz Light" and "Randnotiz Dark"
/// (project "Tagebuch"), adopted 2026-12-10. Palette A (dusty blue), warm cream light mode.
/// Views read colours and fonts from here only. Do not hard-code them in views.
///
/// Contrast ratios quoted below come from the Stitch design notes.
enum Theme {
    enum Colors {
        static let background = Color(light: 0xFBF9F4, dark: 0x1E2630)
        /// Cards, text inputs, grouped containers. One tonal step above `background`.
        static let surface = Color(light: 0xF0EDE5, dark: 0x2A3441)
        static let mutedSurface = Color(light: 0xEAE6DC, dark: 0x323D4A)
        static let border = Color(light: 0xDCD7CD, dark: 0x3A4552)
        static let separator = Color(light: 0xE6E1D6, dark: 0x2F3945)

        /// Light 11.0:1 on background. Dark is a warm off-white, 12.0:1 on background.
        static let primaryText = Color(light: 0x2F3A46, dark: 0xE8E4DA)
        /// Light 5.0:1 on surface, dark 5.9:1 on surface.
        static let secondaryText = Color(light: 0x5B6670, dark: 0xA9B2BC)

        /// The single main action on a screen, and links.
        static let accent = Color(light: 0x3F6F9C, dark: 0x7FA7CC)
        /// Label colour on top of `accent`. White on light (5.3:1), dark slate on dark (6.0:1),
        /// because white on #7FA7CC fails WCAG AA.
        static let onAccent = Color(light: 0xFFFFFF, dark: 0x1E2630)

        /// Warm amber from the UI kit, for small secondary accents. Not for corrections.
        static let tertiary = Color(light: 0x8D641A, dark: 0xCB9A5E)

        /// Correction highlight. Soft yellow, never red. Always pair it with
        /// `onHighlight` text and an underline, icon or label, never colour alone.
        static let highlight = Color(light: 0xFCE7A1, dark: 0x4A4126)
        /// Text on `highlight`. Dark 8.0:1.
        static let onHighlight = Color(light: 0x2F3A46, dark: 0xF3E6B3)

        /// The learner's wrong words in Practice, always struck through. The only red in the
        /// app. Light 6.2:1 on background and 5.6:1 on surface, dark 6.4:1 and 5.3:1.
        static let mistake = Color(light: 0xB3261E, dark: 0xF28B82)
    }

    enum Radius {
        static let button: CGFloat = 12
        static let input: CGFloat = 14
        static let card: CGFloat = 16
        static let badge: CGFloat = 10
    }

    enum Spacing {
        static let screen: CGFloat = 20
        static let card: CGFloat = 20
    }

    /// Source Serif 4 for headlines and dates, Source Sans 3 for everything else.
    /// Every font scales with Dynamic Type through `relativeTo`.
    enum Fonts {
        /// Stitch `headline-md`: the date header on Today.
        static let screenTitle = serif(24, relativeTo: .title2)
        /// Stitch `headline-sm`: month titles and other serif headings inside a screen.
        static let headline = serif(20, relativeTo: .title3)
        /// Stitch `title-md`: card and section titles.
        static let sectionTitle = sans(18, .semibold, relativeTo: .headline)
        /// Stitch `body-lg`: journal text, written and read. Use with `Theme.diaryLineSpacing`.
        static let diary = sans(18, relativeTo: .body)
        /// Stitch `body-md`: other running text, messages, toggles.
        static let body = sans(16, relativeTo: .body)
        /// Stitch `label-lg`.
        static let button = sans(16, .semibold, relativeTo: .callout)
        /// Stitch `body-sm`: timestamps, counts, explanations.
        static let meta = sans(14, relativeTo: .footnote)
        /// Stitch `label-sm`.
        static let caption = sans(12, .medium, relativeTo: .caption)
        /// Rule identifiers such as `kasus.dativ`. The design has no monospaced face, so this uses SF Mono.
        static let code = Font.system(.footnote, design: .monospaced)

        enum Weight {
            case regular, medium, semibold

            fileprivate var sansName: String {
                switch self {
                case .regular: "SourceSans3-Regular"
                case .medium: "SourceSans3-Medium"
                case .semibold: "SourceSans3-SemiBold"
                }
            }
        }

        /// Source Sans 3. Only the bundled weights exist, so pick one here
        /// instead of calling `.weight(_:)` on the result.
        static func sans(_ size: CGFloat, _ weight: Weight = .regular, relativeTo style: Font.TextStyle) -> Font {
            .custom(weight.sansName, size: size, relativeTo: style)
        }

        /// Source Serif 4 SemiBold, the only serif weight bundled.
        static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
            .custom("SourceSerif4Roman-SemiBold", size: size, relativeTo: style)
        }
    }

    /// Muted series colours for Trends. At most four are shown at once. No red.
    static let chartSeries: [Color] = [
        Color(light: 0x3F6F9C, dark: 0x7FA7CC), // dusty blue
        Color(light: 0x6E8F72, dark: 0x9DBFA0), // sage
        Color(light: 0xB08A4E, dark: 0xD6B47E), // sand
        Color(light: 0x7D6E9E, dark: 0xADA0CC), // lavender
    ]

    /// Extra line spacing for diary text. Source Sans 3 at 18pt has a natural
    /// line height of about 25.6pt; this brings it to the 29pt Stitch specifies.
    static let diaryLineSpacing: CGFloat = 3
}

extension Color {
    /// A colour that switches between two hex values with the interface style.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
