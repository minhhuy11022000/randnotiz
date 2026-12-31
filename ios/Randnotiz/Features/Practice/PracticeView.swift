import SwiftUI

/// Practice home: a suggested topic and all others (docs/practice-screens.md, P1).
struct PracticeView: View {
    @Environment(\.services) private var services
    @State private var model: PracticeHomeModel?

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            if let model {
                PracticeHomeContent(model: model)
            }
        }
        .task {
            let model = model ?? PracticeHomeModel(repository: services.practice, answers: services.practiceAnswers)
            self.model = model
            await model.load()
        }
    }
}

private struct PracticeHomeContent: View {
    @Bindable var model: PracticeHomeModel
    @Environment(\.practiceReminder) private var reminder
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                switch model.phase {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                case .failed:
                    GentleMessage(
                        systemImage: "cloud",
                        message: "Couldn't load your practice. Check your connection and try again."
                    )
                    Button("Try again") { Task { await model.load() } }
                        .buttonStyle(.randnotizSecondary)
                case .loaded:
                    if let reminder, reminder.offersReminder, reminder.isDoneToday {
                        ReminderOffer(model: reminder)
                    }
                    if let suggestion = model.suggestion {
                        suggestedCard(suggestion)
                    }
                    Text("All topics")
                        .font(Theme.Fonts.headline)
                        .foregroundStyle(Theme.Colors.primaryText)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 8)
                    topicList
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .sheet(isPresented: $model.showsLevelSheet) {
            Task { await model.levelSheetClosed() }
        } content: {
            PracticeLevelSheet(current: model.level) { await model.saveLevel($0) }
        }
        .fullScreenCover(item: $model.session) {
            Task {
                guard await model.roundClosed(), let reminder else { return }
                await reminder.markDone(on: .now)
                // Takes over what was missed in this round.
                await reminder.refresh()
            }
        } content: { session in
            PracticeRoundView(session: session)
        }
        .practiceNotice($model.notice) {
            if let choice = model.lastChoice { await model.start(choice) }
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .center) {
            Text("Practice")
                .font(Theme.Fonts.serif(28, relativeTo: .title))
                .foregroundStyle(Theme.Colors.primaryText)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            if model.phase == .loaded {
                levelButton
            }
        }
        .frame(minHeight: 44)
    }

    private var levelButton: some View {
        Button {
            model.showsLevelSheet = true
        } label: {
            HStack(spacing: 6) {
                Text("Level \(model.level.rawValue)")
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .accessibilityHidden(true)
            }
            .font(Theme.Fonts.sans(14, .semibold, relativeTo: .footnote))
            .foregroundStyle(Theme.Colors.primaryText)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                    .strokeBorder(Theme.Colors.border)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func suggestedCard(_ suggestion: TopicSuggestion) -> some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Suggested for you")
                    .font(Theme.Fonts.caption)
                    .foregroundStyle(Theme.Colors.secondaryText)
                Text(verbatim: PracticeSyllabus.shared.name(of: suggestion.topic, in: language))
                    .font(Theme.Fonts.headline)
                    .foregroundStyle(Theme.Colors.primaryText)
                Text(verbatim: PracticeSyllabus.shared.examples(of: suggestion.topic, upTo: model.level))
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                Label {
                    reason(suggestion.reason)
                } icon: {
                    Image(systemName: "book")
                }
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
                .padding(.vertical, 8)
                startButton(.topic(suggestion.topic))
            }
        }
    }

    private func reason(_ reason: TopicSuggestion.Reason) -> Text {
        switch reason {
        case .journal(let entries):
            entries == 1
                ? Text("From your journal: 1 entry in 30 days")
                : Text("From your journal: \(entries) entries in 30 days")
        case .tricky:
            Text("You found this one tricky")
        case .startingPoint:
            Text("A good place to start")
        }
    }

    private func startButton(_ choice: PracticeChoice) -> some View {
        Button {
            Task { await model.start(choice) }
        } label: {
            HStack(spacing: 10) {
                if model.starting == choice {
                    ProgressView()
                        .tint(Theme.Colors.onAccent)
                }
                Text("Start round")
            }
        }
        .buttonStyle(.randnotizPrimary)
        .allowsHitTesting(model.starting == nil)
    }

    private var topicList: some View {
        VStack(spacing: 0) {
            topicButton(.mixed)
            ForEach(model.otherTopics) { topic in
                Rectangle()
                    .fill(Theme.Colors.border)
                    .frame(height: 1)
                topicButton(.topic(topic))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.Colors.surface)
        )
    }

    private func topicButton(_ choice: PracticeChoice) -> some View {
        let isOpen = switch choice {
        case .mixed: true
        case .topic(let topic): model.isOpen(topic)
        }
        return Button {
            Task { await model.start(choice) }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    PracticeTopicName(choice: choice)
                        .font(Theme.Fonts.sans(16, .medium, relativeTo: .body))
                        .foregroundStyle(Theme.Colors.primaryText)
                    detail(choice)
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if model.starting == choice {
                    ProgressView()
                } else if isOpen {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Theme.Spacing.card)
            .padding(.vertical, 14)
            .opacity(isOpen ? 1 : 0.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isOpen)
        .allowsHitTesting(model.starting == nil)
    }

    private func detail(_ choice: PracticeChoice) -> Text {
        guard case .topic(let topic) = choice else { return Text("A bit of everything") }
        guard model.isOpen(topic) else {
            return Text("From level \(PracticeSyllabus.shared.firstLevel(of: topic).rawValue)")
        }
        let stats = model.stats(for: topic)
        return stats.showsScore
            ? Text("\(stats.correct) of the last \(stats.answered) correct")
            : Text("New")
    }
}

/// A topic's name in the interface language, or "Mixed".
struct PracticeTopicName: View {
    let choice: PracticeChoice
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        switch choice {
        case .mixed: Text("Mixed")
        case .topic(let topic): Text(verbatim: PracticeSyllabus.shared.name(of: topic, in: language))
        }
    }
}

extension View {
    /// The calm message when a round could not start.
    func practiceNotice(_ notice: Binding<PracticeNotice?>, retry: @escaping @MainActor () async -> Void) -> some View {
        let isShown = Binding(
            get: { notice.wrappedValue != nil },
            set: { if !$0 { notice.wrappedValue = nil } }
        )
        return alert(
            notice.wrappedValue == .noQuestions ? Text("Nothing new here") : Text("No connection"),
            isPresented: isShown,
            presenting: notice.wrappedValue
        ) { notice in
            switch notice {
            case .offline:
                Button("Try again") { Task { await retry() } }
                Button("Cancel", role: .cancel) {}
            case .noQuestions:
                Button("Back", role: .cancel) {}
            }
        } message: { notice in
            switch notice {
            case .offline:
                Text("Couldn't load your practice. Check your connection and try again.")
            case .noQuestions:
                Text("No new questions here right now. Try another topic.")
            }
        }
    }
}

#Preview("Home") {
    PracticeView()
}

#Preview("Home, dark") {
    PracticeView()
        .preferredColorScheme(.dark)
}

#Preview("No network") {
    PracticeView()
        .environment(\.services, .mock(options: .init(latency: .zero, simulatePracticeOffline: true)))
}
