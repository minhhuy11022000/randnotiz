import SwiftUI

/// D4. Every rule the user repeats across entries, most frequent first.
struct RecurringErrorsView: View {
    let errors: [RecurringError]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if errors.isEmpty {
                    GentleMessage(systemImage: "sparkles", message: "No recurring errors yet. Nice work.")
                }
                ForEach(errors) { error in
                    NavigationLink {
                        RecurringErrorDetailView(error: error)
                    } label: {
                        SurfaceCard { RecurringErrorRow(error: error) }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Colors.background)
        .navigationTitle("Recurring errors")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Category, rule, number of entries and last seen.
struct RecurringErrorRow: View {
    let error: RecurringError
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                CategoryTag(category: error.category)
                Text(RuleTaxonomy.shared.name(for: error.ruleID, in: language))
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(error.entryCount == 1 ? "1 entry" : "\(error.entryCount) entries")
                    Text(verbatim: "·")
                        .accessibilityHidden(true)
                    Text("Last seen \(error.lastSeen, format: .dateTime.day().month())")
                }
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Examples of one recurring error from past entries. Shows the corrected fragments only.
struct RecurringErrorDetailView: View {
    let error: RecurringError

    @Environment(\.services) private var services
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()
    /// `nil` while loading.
    @State private var examples: [RecurringExample]?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    CategoryTag(category: error.category)
                    Text(RuleTaxonomy.shared.name(for: error.ruleID, in: language))
                        .font(Theme.Fonts.headline)
                        .foregroundStyle(Theme.Colors.primaryText)
                    Text("In \(error.entryCount) entries in the last \(TrendService.recurringWindowDays) days")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }

                if let examples {
                    if examples.isEmpty {
                        GentleMessage(systemImage: "cloud", message: "Couldn't load examples right now.")
                    }
                    ForEach(examples) { exampleSection($0) }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Colors.background)
        .navigationTitle("Examples")
        .navigationBarTitleDisplayMode(.inline)
        .task { examples = await RecurringExamples.load(for: error, from: services.corrections) }
    }

    private func exampleSection(_ example: RecurringExample) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(example.date, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(Theme.Fonts.caption)
                .foregroundStyle(Theme.Colors.secondaryText)
            CorrectionFragments(correction: example.correction)
            Text(example.correction.explanation)
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }
}

#Preview("List") {
    NavigationStack {
        RecurringErrorsView(errors: [
            RecurringError(category: .kasus, ruleID: "kasus.dativ.mit", occurrences: [
                .init(entryID: UUID(), date: .now),
                .init(entryID: UUID(), date: .now.addingTimeInterval(-3 * 86_400)),
                .init(entryID: UUID(), date: .now.addingTimeInterval(-9 * 86_400)),
            ]),
        ])
    }
}

#Preview("Empty") {
    NavigationStack { RecurringErrorsView(errors: []) }
}
