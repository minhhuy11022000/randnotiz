import SwiftUI

/// Which fields of the learner's cards hold the word and its meaning.
struct SentenceFieldsSheet: View {
    @Bindable var model: SentenceHomeModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Word and meaning")
                    .font(Theme.Fonts.screenTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Text("Everyone builds their cards differently. Tell Randnotiz where to look.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                ForEach(model.noteTypes) { card($0) }
            }
            .padding(Theme.Spacing.screen)
            .padding(.top, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button("Done") { dismiss() }
                .buttonStyle(.randnotizPrimary)
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 12)
                .background(Theme.Colors.background)
        }
        .background(Theme.Colors.background)
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
    }

    private func card(_ type: AnkiPackage.NoteType) -> some View {
        let fields = model[fieldsOf: type]
        return SurfaceCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: type.name)
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                row("Word") {
                    Picker("Word", selection: $model[fieldsOf: type].word) {
                        ForEach(type.fields.indices, id: \.self) { Text(verbatim: type.fields[$0]).tag($0) }
                    }
                }
                row("Meaning") {
                    Picker("Meaning", selection: $model[fieldsOf: type].meaning) {
                        Text("None").tag(Int?.none)
                        ForEach(type.fields.indices, id: \.self) { Text(verbatim: type.fields[$0]).tag(Int?.some($0)) }
                    }
                }
                if let example = model.library.example(of: type, in: model.progress.decks, fields: fields) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: example.text)
                            .font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                            .foregroundStyle(Theme.Colors.primaryText)
                        Text(verbatim: example.meaning)
                            .font(Theme.Fonts.meta)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    private func row(_ title: LocalizedStringKey, @ViewBuilder picker: () -> some View) -> some View {
        HStack {
            Text(title)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
            Spacer(minLength: 12)
            picker()
                .labelsHidden()
                .tint(Theme.Colors.accent)
        }
        .frame(minHeight: 44)
    }
}
