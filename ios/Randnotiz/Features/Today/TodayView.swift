import SwiftUI

/// B1. Today: write today's German entry.
struct TodayView: View {
    @Environment(\.services) private var services
    @Environment(\.writingReminder) private var reminder
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: TodayViewModel?

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            if let model {
                TodayContent(model: model)
            }
        }
        .task {
            guard model == nil else { return }
            let model = TodayViewModel(entries: services.entries)
            self.model = model
            await model.load()
        }
        .onChange(of: scenePhase) {
            guard scenePhase == .active, let model else { return }
            Task { await model.refreshForNewDay() }
        }
        .onChange(of: model?.lastEntryDay) { _, day in
            guard let day else { return }
            Task { await reminder?.markDone(on: day) }
        }
    }
}

private struct TodayContent: View {
    @Bindable var model: TodayViewModel
    @Environment(\.writingReminder) private var reminder
    @FocusState private var isEditorFocused: Bool
    @State private var reviewedEntry: Entry?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.top, 12)
                .padding(.bottom, 16)
            editorCard
            metaRow
                .padding(.horizontal, 4)
                .padding(.vertical, 12)
            if let message = model.errorMessage {
                errorBanner(message)
                    .padding(.bottom, 10)
            }
            if model.phase == .editing, !model.isEditingSavedEntry {
                GentleNote(
                    systemImage: "sparkles",
                    text: "You get two corrections a day, so finish your entry before you save."
                )
                .padding(.horizontal, 4)
                .padding(.bottom, 12)
            }
            if case .saved = model.phase, let reminder, reminder.offersReminder {
                ReminderOffer(model: reminder)
                    .padding(.bottom, 12)
            }
            actions
                .padding(.bottom, 12)
        }
        .padding(.horizontal, Theme.Spacing.screen)
        .animation(.easeInOut(duration: 0.2), value: model.phase)
        .sheet(item: $model.entryToReview) { entry in
            CorrectionResultView(entry: entry, mode: .requestNew)
        }
        .sheet(item: $reviewedEntry) { entry in
            CorrectionResultView(entry: entry, mode: .showStored)
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .center) {
            Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(Theme.Fonts.screenTitle)
                .foregroundStyle(Theme.Colors.primaryText)
            Spacer(minLength: 12)
            StreakBadge(days: model.streak)
        }
    }

    private var editorCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Theme.Radius.input, style: .continuous)
                .fill(Theme.Colors.surface)

            if model.phase == .loading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if isReadOnly {
                ScrollView {
                    diaryText(Text(model.text))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Spacing.card)
                }
            } else {
                if model.text.isEmpty {
                    // Pass the colour in: a foregroundStyle applied outside diaryText would lose to the one inside.
                    diaryText(Text(verbatim: WritingPrompt.of(.now, calendar: .current).question), color: Theme.Colors.secondaryText)
                        .padding(Theme.Spacing.card)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextEditor(text: $model.text)
                    .font(Theme.Fonts.diary)
                    .lineSpacing(Theme.diaryLineSpacing)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .scrollContentBackground(.hidden)
                    .focused($isEditorFocused)
                    .disabled(model.phase == .saving)
                    .opacity(model.phase == .saving ? 0.75 : 1)
                    // TextEditor has its own inset of about 5 pt horizontally and 8 pt vertically.
                    .padding(.horizontal, Theme.Spacing.card - 5)
                    .padding(.vertical, Theme.Spacing.card - 8)
                    // German for the editor's spelling and keyboard; the label stays in the interface language.
                    .environment(\.locale, Locale(identifier: "de_DE"))
                    .accessibilityLabel(Text("Today's entry"))
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var metaRow: some View {
        HStack {
            if case .saved = model.phase {
                Label("Saved today", systemImage: "checkmark.circle")
            } else {
                Label(
                    model.inputMethod == .typed ? "Typed" : "Voice",
                    systemImage: model.inputMethod == .typed ? "keyboard" : "waveform"
                )
            }
            Spacer()
            Text(model.wordCount == 1 ? "1 word" : "\(model.wordCount) words")
        }
        .font(Theme.Fonts.meta)
        .foregroundStyle(Theme.Colors.secondaryText)
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 10) {
            switch model.phase {
            case .saved(let entry):
                Button("Edit entry", systemImage: "square.and.pencil") {
                    model.startEditing()
                    isEditorFocused = true
                }
                .buttonStyle(.randnotizSecondary)
                Button("See corrections") {
                    reviewedEntry = entry
                }
                .buttonStyle(.randnotizPrimary)
            default:
                if model.isEditingSavedEntry {
                    Button("Cancel editing") {
                        isEditorFocused = false
                        model.cancelEditing()
                    }
                    .buttonStyle(.randnotizSecondary)
                    .disabled(model.phase == .saving)
                }
                saveButton
            }
        }
    }

    private var saveButton: some View {
        Button {
            isEditorFocused = false
            Task { await model.save() }
        } label: {
            if model.phase == .saving {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(Theme.Colors.onAccent)
                    Text("Saving…")
                }
            } else {
                Text("Save")
            }
        }
        .buttonStyle(.randnotizPrimary)
        .disabled(!model.canSave && model.phase != .saving)
        .allowsHitTesting(model.canSave)
    }

    private func errorBanner(_ message: String) -> some View {
        // `message` is the English text; look it up so it follows the interface language.
        Label(LocalizedStringKey(message), systemImage: "wifi.exclamationmark")
            .font(Theme.Fonts.meta)
            .foregroundStyle(Theme.Colors.primaryText)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                    .fill(Theme.Colors.mutedSurface)
            )
    }

    // MARK: Helpers

    private var isReadOnly: Bool {
        if case .saved = model.phase { return true }
        return false
    }

    private func diaryText(_ text: Text, color: Color = Theme.Colors.primaryText) -> some View {
        text
            .font(Theme.Fonts.diary)
            .lineSpacing(Theme.diaryLineSpacing)
            .foregroundStyle(color)
    }
}

#Preview("Today") {
    TodayView()
        .environment(\.services, .mock(options: .init(latency: .milliseconds(150))))
}

#Preview("Today, dark") {
    TodayView()
        .environment(\.services, .mock(options: .init(latency: .milliseconds(150))))
        .preferredColorScheme(.dark)
}
