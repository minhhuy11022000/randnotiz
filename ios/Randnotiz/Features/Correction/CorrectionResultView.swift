import SwiftUI

/// C1. Correction result, presented after saving or from a saved entry.
struct CorrectionResultView: View {
    enum Mode {
        /// Ask the service for a fresh correction (right after saving).
        case requestNew
        /// Show the stored correction, requesting one only if none exists yet.
        case showStored
    }

    let entry: Entry
    let mode: Mode

    @Environment(\.services) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var outcome: CorrectionOutcome?

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if let outcome {
                        EntryCorrectionSection(entry: entry, outcome: outcome)
                    } else {
                        loading
                    }
                }
                .padding(Theme.Spacing.screen)
            }
            .background(Theme.Colors.background)
            .navigationTitle(Text(entry.entryDate, format: .dateTime.weekday(.wide).month(.wide).day()))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button("Done") { dismiss() }
                    .buttonStyle(.randnotizPrimary)
                    .padding(.horizontal, Theme.Spacing.screen)
                    .padding(.vertical, 12)
                    .background(Theme.Colors.background)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: outcome)
        .task { await load() }
    }

    private var loading: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("Checking your entry")
                .font(Theme.Fonts.diary)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }

    private func load() async {
        guard outcome == nil else { return }
        if mode == .showStored, let stored = await services.corrections.storedCorrection(for: entry.id) {
            outcome = stored
        } else {
            outcome = await services.corrections.requestCorrection(for: entry)
        }
    }
}

#Preview {
    CorrectionResultView(
        entry: Entry(
            id: UUID(), userID: MockData.userID,
            originalText: "Heute ich bin mit meine Freundin im Park gewesen, weil ich bin müde war.",
            correctedText: nil, inputMethod: .typed, sttEngine: nil, sttVersion: nil,
            entryDate: .now, createdAt: .now, updatedAt: .now
        ),
        mode: .requestNew
    )
}
