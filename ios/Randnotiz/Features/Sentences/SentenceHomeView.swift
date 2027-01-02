import SwiftUI
import UniformTypeIdentifiers

/// Import words from Anki, choose decks, start a round (docs/plans/3-sentence-practice.md).
struct SentenceHomeView: View {
    let level: PracticeLevel
    @Environment(\.services) private var services
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: SentenceHomeModel?

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            if let model, model.isLoaded {
                SentenceHomeContent(model: model, level: level)
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Write sentences")
        .navigationBarTitleDisplayMode(.inline)
        // Again on every return to the app, because the learner may just have synced on the computer.
        .task(id: scenePhase) {
            guard scenePhase == .active || model == nil else { return }
            let model = model ?? SentenceHomeModel(
                store: services.sentences, service: services.sentenceChecks, ankiSync: services.ankiSync
            )
            self.model = model
            await model.load()
        }
    }
}

private struct SentenceHomeContent: View {
    @Bindable var model: SentenceHomeModel
    let level: PracticeLevel
    @Environment(\.ankiInbox) private var inbox
    @Environment(\.practiceReminder) private var reminder
    @State private var showsFilePicker = false
    @State private var showsFields = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let problem = model.importProblem { importProblem(problem) }
                if model.hasWords {
                    startCard
                    deckSection
                    cardFieldsButton
                    updateSection
                } else {
                    firstImport
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .refreshable { await model.load() }
        // Anki's file types are unknown to iOS, so every file can be picked and is checked afterwards.
        .fileImporter(isPresented: $showsFilePicker, allowedContentTypes: [.item]) { result in
            guard case .success(let url) = result else { return }
            Task { await model.importFile(at: url) }
        }
        // Initial, because the file can also open the app.
        .onChange(of: inbox?.file, initial: true) {
            guard let file = inbox?.take() else { return }
            Task {
                await model.importFile(at: file)
                // iOS put this copy into the app's own inbox. Nothing else removes it.
                if file.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: file) }
            }
        }
        .sheet(isPresented: $showsFields) { SentenceFieldsSheet(model: model) }
        .fullScreenCover(item: $model.round) { round in
            SentenceRoundView(round: round) {
                Task { await reminder?.markDone(on: .now) }
            }
        }
    }

    // MARK: First import

    private var firstImport: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Practise the words you learn in Anki")
                    .font(Theme.Fonts.headline)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Text("Write a sentence with 5 of your words. AI then checks spelling, meaning and how natural it sounds.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                steps
                importButton("Import from Anki")
                    .buttonStyle(.randnotizPrimary)
                Text("Your words stay on this device. When you have sentences checked, those words and sentences are sent to an AI service.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 10) {
            step(1, "In Anki on your iPhone, tap Add/Export below your decks, then Export to Share.")
            step(2, "Choose Save to Files.")
            step(3, "Come back here and pick that file.")
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: "\(number).")
                .font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                .foregroundStyle(Theme.Colors.accent)
            Text(text)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func importButton(_ title: LocalizedStringKey) -> some View {
        Button {
            showsFilePicker = true
        } label: {
            HStack(spacing: 10) {
                if model.isImporting { ProgressView() }
                Text(model.isImporting ? "Reading your words" : title)
            }
        }
        .disabled(model.isImporting)
    }

    private func importProblem(_ problem: SentenceHomeModel.ImportProblem) -> some View {
        Label {
            switch problem {
            case .notAnki: Text("This isn't an Anki file. Its name should end in .colpkg or .apkg.")
            case .unreadable: Text("Couldn't read this Anki file. Export it again and retry.")
            case .noWords: Text("There are no cards in this file.")
            }
        } icon: {
            Image(systemName: "exclamationmark.circle")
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

    // MARK: With words

    private var startCard: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Write 5 sentences")
                    .font(Theme.Fonts.headline)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Group {
                    if model.progress.decks.isEmpty {
                        Text("Choose the decks you want to practise.")
                    } else {
                        Text(model.words.count == 1 ? "1 word to pick from" : "\(model.words.count) words to pick from")
                    }
                }
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
                if let left = model.checksLeft {
                    Label {
                        switch left {
                        case 0: Text("No checks left today. New ones tomorrow.")
                        case 1: Text("1 check left today")
                        default: Text("\(left) checks left today")
                        }
                    } icon: {
                        Image(systemName: "sparkles")
                    }
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
                }
                Button("Start round") { model.start(level: level) }
                    .buttonStyle(.randnotizPrimary)
                    .disabled(!model.canStart)
                    .padding(.top, 8)
            }
        }
    }

    @ViewBuilder
    private var deckSection: some View {
        Text("Your decks")
            .font(Theme.Fonts.headline)
            .foregroundStyle(Theme.Colors.primaryText)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 8)
        LazyVStack(spacing: 0) {
            ForEach(model.decks) { deck in
                if deck != model.decks.first {
                    Rectangle()
                        .fill(Theme.Colors.border)
                        .frame(height: 1)
                }
                deckRow(deck)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.Colors.surface)
        )
    }

    private func deckRow(_ deck: SentenceLibrary.Deck) -> some View {
        let isChosen = model.progress.decks.contains(deck.name)
        return Button {
            Task { await model.toggle(deck) }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: deck.title)
                        .font(Theme.Fonts.sans(16, .medium, relativeTo: .body))
                        .foregroundStyle(Theme.Colors.primaryText)
                    Text(deck.count == 1 ? "1 word" : "\(deck.count) words")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChosen ? Theme.Colors.accent : Theme.Colors.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.card)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    @ViewBuilder
    private var cardFieldsButton: some View {
        if !model.noteTypes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Button("Check what counts as word and meaning") { showsFields = true }
                    .buttonStyle(.randnotizSecondary)
                if let word = model.words.first {
                    Text("For example: \(word.text)")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .lineLimit(2)
                }
            }
        }
    }

    private var updateSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            importButton("Import again")
                .buttonStyle(.randnotizSecondary)
            Group {
                if model.isSynced {
                    Text("New words in Anki? Sync again on your computer, then pull down here. Your progress stays.")
                } else {
                    Text("New words in Anki? Export and import again. Your decks and progress stay.")
                }
            }
            .font(Theme.Fonts.meta)
            .foregroundStyle(Theme.Colors.secondaryText)
        }
    }
}

#Preview("First visit") {
    NavigationStack { SentenceHomeView(level: .b1) }
}

#Preview("With words") {
    NavigationStack { SentenceHomeView(level: .b1) }
        .environment(\.services, .mock(options: .init(latency: .milliseconds(150)), sentences: .preview))
}
