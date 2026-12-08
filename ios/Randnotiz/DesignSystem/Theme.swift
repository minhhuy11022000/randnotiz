import SwiftUI
import UIKit

/// Design tokens for Palette A (dusty blue), chosen 2026-11-04.
/// Views read colours from here only. Do not hard-code colours in views.
///
/// Light values come from `docs/Randnotiz Palette Options.md`.
/// Dark values for background and accent come from the screens spec; the other
/// dark values are first proposals and have not been contrast-measured yet.
enum Theme {
    enum Colors {
        static let background = Color(light: 0xFBF9F4, dark: 0x1E2630)
        static let surface = Color(light: 0xF0EDE5, dark: 0x28323E)
        static let mutedSurface = Color(light: 0xEAE6DC, dark: 0x323D4A)
        static let border = Color(light: 0xDCD7CD, dark: 0x3A4552)
        static let separator = Color(light: 0xE6E1D6, dark: 0x2F3945)

        static let primaryText = Color(light: 0x2F3A46, dark: 0xE8EBEE)
        static let secondaryText = Color(light: 0x5B6670, dark: 0xA7B1BB)

        static let accent = Color(light: 0x3F6F9C, dark: 0x7FA7CC)
        /// Label colour on top of `accent`. White on light, dark slate on dark,
        /// because white on #7FA7CC fails WCAG AA.
        static let onAccent = Color(light: 0xFFFFFF, dark: 0x1E2630)

        /// Correction highlight. Soft yellow, never red.
        static let highlight = Color(light: 0xFCE7A1, dark: 0x5E5432)
    }

    enum Radius {
        static let button: CGFloat = 12
        static let card: CGFloat = 16
        static let badge: CGFloat = 10
    }

    enum Spacing {
        static let screen: CGFloat = 20
        static let card: CGFloat = 20
    }

    enum Fonts {
        static let screenTitle = Font.title2.weight(.bold)
        static let sectionTitle = Font.headline
        static let diary = Font.body
        static let button = Font.callout.weight(.medium)
        static let meta = Font.footnote
        static let caption = Font.caption.weight(.medium)
    }

    /// Muted series colours for Trends. At most four are shown at once. No red.
    static let chartSeries: [Color] = [
        Color(light: 0x3F6F9C, dark: 0x7FA7CC), // dusty blue
        Color(light: 0x6E8F72, dark: 0x9DBFA0), // sage
        Color(light: 0xB08A4E, dark: 0xD6B47E), // sand
        Color(light: 0x7D6E9E, dark: 0xADA0CC), // lavender
    ]

    /// Line spacing for diary text, giving roughly 1.5 line height at body size.
    static let diaryLineSpacing: CGFloat = 6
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
