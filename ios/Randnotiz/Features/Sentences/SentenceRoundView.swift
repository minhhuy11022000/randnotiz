import SwiftUI

/// The full-screen round: one word at a time, then the feedback on all sentences.
struct SentenceRoundView: View {
    @Bindable var round: SentenceRound
    /// Called once the sentences are checked.
    var onChecked: () -> Void = {}

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            switch round.phase {
            case .writing, .checking: SentenceWritingView(round: round)
            case .checked(let feedback): SentenceResultView(round: round, feedback: feedback)
            }
        }
        .onChange(of: round.phase) { _, phase in
            if case .checked = phase { onChecked() }
        }
    }
}

private struct SentenceWritingView: View {
    @Bindable var round: SentenceRound
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isEditorFocused: Bool
    @State private var asksToClose = false

    private var isChecking: Bool { round.phase == .checking }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    wordHeader
                    editor
                    if let problem = round.problem { problemNote(problem) }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            actions
        }
        .onAppear { isEditorFocused = true }
        .interactiveDismissDisabled(round.hasUncheckedText)
        .confirmationDialog("Close without checking?", isPresented: $asksToClose, titleVisibility: .visible) {
            Button("Discard sentences", role: .destructive) { dismiss() }
            Button("Keep writing", role: .cancel) {}
        } message: {
            Text("Your sentences aren't saved.")
        }
    }

    private var topBar: some View {
        VStack(spacing: 8) {
            ZStack {
                Text("\(round.index + 1) of \(round.words.count)")
                    .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.secondaryText)
                HStack {
                    Button {
                        if round.hasUncheckedText { asksToClose = true } else { dismiss() }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .foregroundStyle(Theme.Colors.primaryText)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Close"))
                    Spacer()
                }
                // Lines the icon up with the text below it.
                .padding(.leading, -12)
            }
            ProgressView(value: Double(round.index + 1), total: Double(max(round.words.count, 1)))
                .tint(Theme.Colors.accent)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Spacing.screen)
    }

    private var wordHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Write a sentence with")
                .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                .foregroundStyle(Theme.Colors.secondaryText)
            Text(german: round.word.text)
                .font(Theme.Fonts.serif(28, relativeTo: .title))
                .foregroundStyle(Theme.Colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !round.word.meaning.isEmpty {
                Text(verbatim: round.word.meaning)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                round.swapWord()
            } label: {
                Label("Another word", systemImage: "arrow.triangle.2.circlepath")
                    .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
                    .foregroundStyle(Theme.Colors.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isChecking)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var editor: some View {
        TextField("Your sentence", text: $round.text, axis: .vertical)
            .font(Theme.Fonts.diary)
            .lineSpacing(Theme.diaryLineSpacing)
            .foregroundStyle(Theme.Colors.primaryText)
            .lineLimit(3...8)
            .focused($isEditorFocused)
            // Autocorrection would hide the mistakes this is about.
            .autocorrectionDisabled()
            .disabled(isChecking)
            .padding(Theme.Spacing.card)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.input, style: .continuous)
                    .fill(Theme.Colors.surface)
            )
            // German for the keyboard, as in Today.
            .environment(\.locale, Locale(identifier: "de_DE"))
            .accessibilityLabel(Text("Your sentence"))
    }

    private func problemNote(_ problem: SentenceRound.Problem) -> some View {
        Group {
            switch problem {
            case .unavailable:
                Text("Couldn't check your sentences right now. They are still here, try again in a moment.")
            case .limitReached:
                Text("You've used all checks for today. New ones come tomorrow.")
            }
        }
        .font(Theme.Fonts.body)
        .foregroundStyle(Theme.Colors.primaryText)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                .fill(Theme.Colors.mutedSurface)
        )
    }

    private var actions: some View {
        HStack(spacing: 12) {
            if !round.isFirst {
                Button("Back") { round.back() }
                    .buttonStyle(.randnotizSecondary)
                    .disabled(isChecking)
            }
            Button {
                if round.isLast { isEditorFocused = false }
                Task { await round.goOn() }
            } label: {
                HStack(spacing: 10) {
                    if isChecking {
                        ProgressView()
                            .tint(Theme.Colors.onAccent)
                    }
                    Text(isChecking ? "Checking" : round.isLast ? "Check sentences" : "Next")
                }
            }
            .buttonStyle(.randnotizPrimary)
            .disabled(!round.canGoOn)
            .allowsHitTesting(!isChecking)
        }
        .padding(.horizontal, Theme.Spacing.screen)
        .padding(.vertical, 12)
    }
}

extension Text {
    /// German words inside the interface, so VoiceOver reads them in German.
    init(german text: String) {
        var german = AttributedString(text)
        german.languageIdentifier = "de"
        self.init(german)
    }
}

#Preview("Round") {
    SentenceRoundView(round: SentenceRound(
        words: [
            SentenceWord(id: "1", text: "jdm Bescheid geben", meaning: "jemanden über etwas informieren (to let sb know)"),
            SentenceWord(id: "2", text: "der Vorschlag", meaning: "eine Idee für andere (suggestion)"),
        ],
        level: .b1,
        service: MockSentenceChecker()
    ))
}
