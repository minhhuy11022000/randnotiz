import SwiftUI

/// Rounded surface used for cards and the input area.
struct SurfaceCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(Theme.Spacing.card)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.Colors.surface)
            )
    }
}

/// Small, quiet streak indicator for the Today header.
struct StreakBadge: View {
    let days: Int

    var body: some View {
        Label {
            Text(days == 1 ? "1 day" : "\(days) days")
        } icon: {
            Image(systemName: "leaf")
        }
        .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
        .foregroundStyle(Theme.Colors.secondaryText)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous)
                .fill(Theme.Colors.mutedSurface.opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous)
                .strokeBorder(Theme.Colors.border)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Streak: \(days) days"))
    }
}

/// Category tag shown on correction rows, for example "Kasus".
struct CategoryTag: View {
    let category: ErrorCategory

    var body: some View {
        Text(LocalizedStringKey(category.displayName))
            .font(Theme.Fonts.caption)
            .foregroundStyle(Theme.Colors.onHighlight)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Theme.Colors.highlight)
            )
    }
}

/// Calm full-width message used for empty and error states.
struct GentleMessage: View {
    let systemImage: String
    let message: LocalizedStringKey

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(Theme.Colors.accent)
            Text(message)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 16)
    }
}
