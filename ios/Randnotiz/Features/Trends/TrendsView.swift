import Charts
import SwiftUI

/// D3. Errors per category per week, the most recurring errors, and how Practice goes.
struct TrendsView: View {
    /// Trends appear after this many entries.
    static let minimumEntries = 5
    /// The chart shows at most this many categories at once.
    static let maxSeries = 4

    @Environment(\.services) private var services
    @State private var events: [ErrorEvent] = []
    @State private var correctedEntryDates: [Date] = []
    @State private var entryCount = 0
    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var includeVoicePunctuation = false
    @State private var categoryFilter: ErrorCategory?
    @State private var practice: PracticeTrendsModel?
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        // The rounds are attached to a stack that is always there, so no refresh can close one.
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            if let practice {
                content.modifier(PracticeTrendsRounds(model: practice))
            }
        }
        .task {
            let practice = practice ?? PracticeTrendsModel(repository: services.practice, answers: services.practiceAnswers)
            self.practice = practice
            async let journal: Void = load()
            async let rounds: Void = practice.load()
            _ = await (journal, rounds)
        }
    }

    private var content: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                    } else if loadFailed {
                        GentleMessage(systemImage: "cloud", message: "Couldn't load your trends. Check your connection and try again.")
                        Button("Try again") { Task { await load() } }
                            .buttonStyle(.randnotizSecondary)
                    } else if entryCount < Self.minimumEntries {
                        GentleMessage(systemImage: "chart.line.uptrend.xyaxis", message: "Trends appear after a few entries. Keep writing.")
                        practiceSection
                    } else {
                        chartCard
                        recurringCard
                        Toggle("Include voice punctuation", isOn: $includeVoicePunctuation)
                            .font(Theme.Fonts.body)
                            .foregroundStyle(Theme.Colors.primaryText)
                            .tint(Theme.Colors.accent)
                        practiceSection
                        Button("Export flashcards", systemImage: "rectangle.stack") {}
                            .buttonStyle(.randnotizSecondary)
                            .disabled(true)
                        Text("Flashcard export comes in a later update.")
                            .font(Theme.Fonts.meta)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                }
                .padding(Theme.Spacing.screen)
            }
            .background(Theme.Colors.background)
            .navigationTitle("Trends")
            .toolbar {
                if !isLoading && !loadFailed && entryCount >= Self.minimumEntries {
                    filterMenu
                }
            }
        }
    }

    // MARK: Derived data

    private var weeklyCounts: [WeeklyCategoryCount] {
        TrendService.weeklyCounts(
            events: events,
            correctedEntryDates: correctedEntryDates,
            includeVoicePunctuation: includeVoicePunctuation
        )
    }

    private var visibleCategories: [ErrorCategory] {
        if let categoryFilter { return [categoryFilter] }
        return TrendService.topCategories(weeklyCounts, limit: Self.maxSeries)
    }

    private var chartData: [WeeklyCategoryCount] {
        let visible = Set(visibleCategories)
        return weeklyCounts.filter { visible.contains($0.category) }
    }

    private var recurring: [RecurringError] {
        TrendService.recurringErrors(events: events, includeVoicePunctuation: includeVoicePunctuation)
    }

    // MARK: Sections

    private var chartCard: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Errors per week")
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                if chartData.isEmpty {
                    Text("No errors in the last \(TrendService.weeksShown) weeks.")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                } else {
                    chart
                }
            }
        }
    }

    private var chart: some View {
        Chart(chartData) { point in
            LineMark(
                x: .value("Week", point.weekStart, unit: .weekOfYear),
                y: .value("Errors", point.count)
            )
            .foregroundStyle(by: .value("Category", categoryName(point.category)))
            .interpolationMethod(.monotone)
            PointMark(
                x: .value("Week", point.weekStart, unit: .weekOfYear),
                y: .value("Errors", point.count)
            )
            .foregroundStyle(by: .value("Category", categoryName(point.category)))
            .symbolSize(24)
        }
        .chartForegroundStyleScale(
            domain: visibleCategories.map(categoryName),
            range: Array(Theme.chartSeries.prefix(visibleCategories.count))
        )
        .chartLegend(position: .bottom, alignment: .leading)
        .chartXAxis {
            AxisMarks(values: .stride(by: .weekOfYear, count: 2)) {
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .frame(height: 220)
    }

    private var recurringCard: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Recurring this month")
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                if recurring.isEmpty {
                    Text("No recurring errors yet. Nice work.")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                } else {
                    ForEach(recurring.prefix(3)) { error in
                        NavigationLink {
                            RecurringErrorDetailView(error: error)
                        } label: {
                            RecurringErrorRow(error: error)
                        }
                        .buttonStyle(.plain)
                    }
                    if recurring.count > 3 {
                        NavigationLink("See all") {
                            RecurringErrorsView(errors: recurring)
                        }
                        .font(Theme.Fonts.button)
                        .tint(Theme.Colors.accent)
                        .frame(minHeight: 44)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var practiceSection: some View {
        if let practice {
            PracticeTrendsSection(model: practice, events: events, correctedEntryDates: correctedEntryDates)
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Category", selection: $categoryFilter) {
                Text("Top categories").tag(ErrorCategory?.none)
                ForEach(ErrorCategory.allCases) { category in
                    Text(LocalizedStringKey(category.displayName)).tag(Optional(category))
                }
            }
        } label: {
            Label("Filter", systemImage: categoryFilter == nil
                ? "line.3.horizontal.decrease.circle"
                : "line.3.horizontal.decrease.circle.fill")
        }
        .tint(Theme.Colors.accent)
    }

    /// Category names as plain strings, which Charts needs for its legend and colour domain.
    private func categoryName(_ category: ErrorCategory) -> String {
        language.localized(category.displayName)
    }

    private func load() async {
        // Data from an earlier visit stays on screen while it refreshes.
        isLoading = entryCount == 0
        let now = Date.now
        let since = TrendService.windowStart(weeks: TrendService.weeksShown, now: now)
        // The end of this week, so today's entry is inside the interval.
        let end = Calendar.current.dateInterval(of: .weekOfYear, for: now)?.end ?? now
        do {
            async let fetchedEvents = services.errorEvents.fetchEvents(since: since)
            async let windowEntries = services.entries.fetchEntries(in: DateInterval(start: since, end: end))
            async let recent = services.entries.fetchRecent(limit: Self.minimumEntries)
            let (loadedEvents, entries, recentEntries) = try await (fetchedEvents, windowEntries, recent)
            events = loadedEvents
            correctedEntryDates = entries.filter { $0.correctedText != nil }.map(\.entryDate)
            entryCount = recentEntries.count
            loadFailed = false
        } catch {
            // Left the tab while loading: not a failure, the next visit loads again.
            if Task.isCancelled { return }
            loadFailed = entryCount == 0
        }
        isLoading = false
    }
}

#Preview {
    TrendsView()
}
