import SwiftUI

/// C2. One correction in more depth.
struct CorrectionDetailSheet: View {
    let correction: Correction
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                CategoryTag(category: correction.category)
                Text(RuleTaxonomy.shared.name(for: correction.ruleID, in: language))
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            CorrectionFragments(correction: correction)

            Text(correction.explanation)
                .font(Theme.Fonts.diary)
                .lineSpacing(Theme.diaryLineSpacing)
                .foregroundStyle(Theme.Colors.primaryText)

            Spacer(minLength: 0)

            Button("Got it") { dismiss() }
                .buttonStyle(.randnotizPrimary)
        }
        .padding(Theme.Spacing.screen)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.Colors.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// "You wrote" and "Better", side by side.
struct CorrectionFragments: View {
    let correction: Correction

    var body: some View {
        HStack(spacing: 12) {
            fragment(title: "You wrote", text: correction.original, highlighted: false)
            fragment(title: "Better", text: correction.corrected, highlighted: true)
        }
    }

    private func fragment(title: LocalizedStringKey, text: String, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.Fonts.caption)
                .foregroundStyle(Theme.Colors.secondaryText)
            Text(text)
                .font(Theme.Fonts.sans(18, highlighted ? .medium : .regular, relativeTo: .body))
                .foregroundStyle(highlighted ? Theme.Colors.onHighlight : Theme.Colors.primaryText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                .fill(highlighted ? Theme.Colors.highlight : Theme.Colors.surface)
        )
    }
}

#Preview {
    CorrectionDetailSheet(correction: MockCorrector.correct("Ich war mit meine Freundin im Park.").result.corrections[0])
}
