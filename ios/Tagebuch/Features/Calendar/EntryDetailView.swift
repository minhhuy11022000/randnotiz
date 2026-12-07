import SwiftUI

/// D2. A past entry and its corrections, read-only.
struct EntryDetailView: View {
    let entry: Entry

    @Environment(\.services) private var services
    @State private var outcome: CorrectionOutcome?
    @State private var isLoading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label(
                        entry.inputMethod == .voice ? "Voice" : "Typed",
                        systemImage: entry.inputMethod == .voice ? "waveform" : "keyboard"
                    )
                    Spacer()
                    Text(entry.wordCount == 1 ? "1 word" : "\(entry.wordCount) words")
                }
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)

                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else {
                    // No stored correction is shown the same way as an unavailable one: original only.
                    EntryCorrectionSection(entry: entry, outcome: outcome ?? .unavailable)
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Colors.background)
        .navigationTitle(Text(entry.entryDate, format: .dateTime.weekday(.wide).month(.wide).day()))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            outcome = await services.corrections.storedCorrection(for: entry.id)
            isLoading = false
        }
    }
}
