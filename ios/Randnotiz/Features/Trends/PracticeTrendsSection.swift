import Charts
import SwiftUI

/// The Practice part of Trends (docs/plans/2-practice-tab-spec.md, section 4.5). It stays apart
/// from the journal chart: a week with a lot of practice would otherwise look like a bad week.
struct PracticeTrendsSection: View {
    static let maxPairs = 5

    let model: PracticeTrendsModel
    let events: [ErrorEvent]
    let correctedEntryDates: [Date]
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Practice")
                .font(Theme.Fonts.headline)
                .foregroundStyle(Theme.Colors.primaryText)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8)
            switch model.phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
            case .failed:
                SurfaceCard {
                    VStack(alignment: .leading, spacing: 12) {
                        note("Couldn't load your practice. Check your connection and try again.")
                        Button("Try again") { Task { await model.load() } }
                            .buttonStyle(.randnotizSecondary)
                    }
                }
            case .loaded:
                let weeks = model.weeks
                if weeks.isEmpty {
                    SurfaceCard { note("Your results appear here after your first round in Practice.") }
                } else {
                    accuracyCard(weeks)
                    missedCard
                    comparisonCard
                }
            }
        }
    }

    // MARK: Accuracy

    private func accuracyCard(_ weeks: [WeeklyAccuracy]) -> some View {
        card("Correct answers per week") {
            accuracyChart(weeks)
            if let latest = weeks.last, Calendar.current.isDate(latest.weekStart, equalTo: .now, toGranularity: .weekOfYear) {
                note("This week: \(latest.correct) of \(latest.answered) correct")
            }
        }
    }

    private func accuracyChart(_ weeks: [WeeklyAccuracy]) -> some View {
        let start = TrendService.windowStart(weeks: TrendService.weeksShown)
        let end = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.end ?? .now
        return Chart(weeks) { week in
            LineMark(
                x: .value("Week", week.weekStart, unit: .weekOfYear),
                y: .value("Correct", week.share)
            )
            .foregroundStyle(Theme.chartSeries[0])
            .interpolationMethod(.monotone)
            PointMark(
                x: .value("Week", week.weekStart, unit: .weekOfYear),
                y: .value("Correct", week.share)
            )
            .foregroundStyle(Theme.chartSeries[0])
            .symbolSize(24)
            .accessibilityValue(Text("\(week.correct) of \(week.answered) correct"))
        }
        .chartXScale(domain: start...end)
        .chartYScale(domain: 0...1)
        .chartXAxis {
            AxisMarks(values: .stride(by: .weekOfYear, count: 2)) {
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYAxis {
            AxisMarks(values: [0, 0.5, 1]) {
                AxisGridLine()
                AxisValueLabel(format: FloatingPointFormatStyle<Double>.Percent())
            }
        }
        .frame(height: 180)
    }

    // MARK: Missed pairs

    private var missedCard: some View {
        let pairs = model.missedPairs
        return card("Most missed in Practice") {
            if pairs.isEmpty {
                note("Nothing to repeat right now. Nice work.")
            } else {
                note("From the last \(PracticeTrends.windowDays) days. Tap one to practise it now.")
                VStack(spacing: 0) {
                    ForEach(pairs.prefix(Self.maxPairs)) { missed in
                        if missed.id != pairs.first?.id {
                            Rectangle()
                                .fill(Theme.Colors.border)
                                .frame(height: 1)
                        }
                        pairButton(missed)
                    }
                }
            }
        }
    }

    private func pairButton(_ missed: MissedPair) -> some View {
        let choice = PracticeChoice.pair(missed.pair)
        return Button {
            Task { await model.home.start(choice) }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: missed.pair.name)
                        .font(Theme.Fonts.sans(16, .medium, relativeTo: .body))
                        .foregroundStyle(Theme.Colors.primaryText)
                    Text(verbatim: PracticeSyllabus.shared.name(of: missed.pair.topic, in: language))
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                    note("Missed \(missed.missed) of \(missed.answered)")
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if model.home.starting == choice {
                    ProgressView()
                } else {
                    Image(systemName: "play.circle")
                        .font(.title3)
                        .foregroundStyle(Theme.Colors.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(model.home.starting == nil)
        .accessibilityHint(Text("Starts a round"))
    }

    // MARK: Comparison

    @ViewBuilder
    private var comparisonCard: some View {
        let rows = PracticeTrends.comparisons(
            results: model.results,
            events: events,
            correctedEntryDates: correctedEntryDates
        )
        if !rows.isEmpty {
            card("Practice and journal") {
                note("The last \(PracticeTrends.windowDays) days side by side.")
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(rows) { comparisonRow($0) }
                }
            }
        }
    }

    private func comparisonRow(_ row: PracticeComparison) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            name(of: row)
                .font(Theme.Fonts.sans(16, .medium, relativeTo: .body))
                .foregroundStyle(Theme.Colors.primaryText)
            Text("Practice: \(row.share, format: .percent.precision(.fractionLength(0))) correct")
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
            note("Journal: mistakes in \(row.journalMistakes) of \(row.journalEntries) entries")
            if row.isOnlyRightInPractice {
                Label("You know it in Practice, but it still slips when you write.", systemImage: "pencil.line")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .padding(.top, 2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func name(of row: PracticeComparison) -> Text {
        if row.topics.count == 1, let topic = row.topics.first {
            return Text(verbatim: PracticeSyllabus.shared.name(of: topic, in: language))
        }
        return Text("Verbs with a preposition")
    }

    // MARK: Parts

    private func card(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                content()
            }
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.Fonts.meta)
            .foregroundStyle(Theme.Colors.secondaryText)
    }
}

/// Shows the rounds started from the section. Attached to the whole screen, so a refresh of the
/// content below cannot close a running round.
struct PracticeTrendsRounds: ViewModifier {
    let model: PracticeTrendsModel
    @Bindable private var home: PracticeHomeModel

    init(model: PracticeTrendsModel) {
        self.model = model
        _home = Bindable(model.home)
    }

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: $home.session) {
                Task { await model.roundClosed() }
            } content: { session in
                PracticeRoundView(session: session)
            }
            .practiceNotice($home.notice) {
                if let choice = home.lastChoice { await home.start(choice) }
            }
    }
}
