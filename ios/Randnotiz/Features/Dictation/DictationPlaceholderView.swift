import SwiftUI

/// Stand-in for B2 (Dictation). Speech recognition arrives in Phase 5;
/// until then nothing in the app opens this screen.
struct DictationPlaceholderView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "mic.circle")
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(Theme.Colors.accent)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Dictation is coming soon")
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                Text("For now, type your entry. Even one sentence counts.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Button("Type instead") { dismiss() }
                .buttonStyle(.randnotizPrimary)
        }
        .padding(Theme.Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.background)
        .presentationDetents([.medium])
    }
}

#Preview {
    DictationPlaceholderView()
}
