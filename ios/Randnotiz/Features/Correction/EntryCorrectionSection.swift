import SwiftUI

/// Original/Corrected toggle, the entry text and the correction list.
/// Shared by C1 (Correction result) and D2 (Entry view). The original text is always available.
struct EntryCorrectionSection: View {
    enum TextVersion: Hashable {
        case original
        case corrected
    }

    let entry: Entry
    let outcome: CorrectionOutcome

    @State private var version: TextVersion = .corrected
    @State private var selectedCorrection: Correction?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch outcome {
            case .unavailable:
                GentleNote(systemImage: "cloud", text: "Correction isn't available right now. Your entry is saved.")
                textCard(Text(entry.originalText))

            case .corrected(let result):
                Picker("Version", selection: $version) {
                    Text("Original").tag(TextVersion.original)
                    Text("Corrected").tag(TextVersion.corrected)
                }
                .pickerStyle(.segmented)

                textCard(version == .original
                    ? Text(entry.originalText)
                    : Text(CorrectionHighlighter.highlighted(result)))

                if entry.inputMethod == .voice {
                    GentleNote(systemImage: "waveform", text: "Some punctuation changes may come from voice input.")
                }

                if result.corrections.isEmpty {
                    GentleMessage(systemImage: "sparkles", message: "No corrections needed. Schön geschrieben!")
                } else {
                    correctionList(result.corrections)
                }
            }
        }
        .sheet(item: $selectedCorrection) { correction in
            CorrectionDetailSheet(correction: correction)
        }
    }

    private func textCard(_ text: Text) -> some View {
        SurfaceCard {
            text
                .font(Theme.Fonts.diary)
                .lineSpacing(Theme.diaryLineSpacing)
                .foregroundStyle(Theme.Colors.primaryText)
                .textSelection(.enabled)
        }
    }

    private func correctionList(_ corrections: [Correction]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(corrections.count == 1 ? "1 correction" : "\(corrections.count) corrections")
                .font(Theme.Fonts.sectionTitle)
                .foregroundStyle(Theme.Colors.primaryText)
            ForEach(CorrectionGroup.grouping(corrections)) { group in
                Button {
                    selectedCorrection = group.correction
                } label: {
                    CorrectionRow(correction: group.correction, count: group.count)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct CorrectionRow: View {
    let correction: Correction
    /// How often the entry has this same mistake.
    let count: Int

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    CategoryTag(category: correction.category)
                    if count > 1 {
                        Text(verbatim: "×\(count)")
                            .font(Theme.Fonts.caption)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(correction.original)
                        .strikethrough(color: Theme.Colors.secondaryText)
                        .foregroundStyle(Theme.Colors.secondaryText)
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .accessibilityLabel(Text("becomes"))
                    Text(correction.corrected)
                        .font(Theme.Fonts.sans(18, .medium, relativeTo: .body))
                        .foregroundStyle(Theme.Colors.primaryText)
                }
                .font(Theme.Fonts.diary)
                Text(correction.explanation)
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.Colors.surface)
        )
        .contentShape(Rectangle())
    }
}

/// A small, calm inline note.
struct GentleNote: View {
    let systemImage: String
    let text: LocalizedStringKey

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(Theme.Fonts.meta)
            .foregroundStyle(Theme.Colors.secondaryText)
    }
}
