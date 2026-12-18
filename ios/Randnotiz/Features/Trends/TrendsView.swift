import Charts
import SwiftUI

/// D3. Errors per category per week, plus the most recurring errors.
struct TrendsView: View {
    /// Trends appear after this many entries.
    static let minimumEntries = 5
    /// The chart shows at most this many categories at once.
    static let maxSeries = 4
    static let weeksShown = 8

    @Environment(\.services) private var services
    @State private var events: [ErrorEvent] = []
    @State private var entryCount = 0
    @State private var isLoading = true
    @State private var includeVoicePunctuation = false
    @State private var categoryFilter: ErrorCategory?
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                    } else if entryCount < Self.minimumEntries {
                        GentleMessage(systemImage: "chart.line.uptrend.xyaxis", message: "Trends appear after a few entries. Keep writing.")
                    } else {
                        chartCard
                        recurringCard
                        Toggle("Include voice punctuation", isOn: $includeVoicePunctuation)
                            .font(Theme.Fonts.body)
                            .foregroundStyle(Theme.Colors.primaryText)
                            .tint(Theme.Colors.accent)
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
                if !isLoading && entryCount >= Self.minimumEntries {
                    filterMenu
                }
            }
        }
        .task { await load() }
    }

    // MARK: Derived data

    private var weeklyCounts: [WeeklyCategoryCount] {
        TrendService.weeklyCounts(events: events, includeVoicePunctuation: includeVoicePunctuation)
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
                Chart(chartData) { point in
                    LineMark(
                        x: .value("Week", point.weekStart, unit: .weekOfYear),
                        y: .value("Errors", point.count)
                    )
                    .foregroundStyle(by: .value("Category", categoryName(point.category)))
                    .interpolationMethod(.catmullRom)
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
        }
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
                        HStack(alignment: .firstTextBaseline) {
                            CategoryTag(category: error.category)
                            Text(error.ruleID)
                                .font(Theme.Fonts.code)
                                .foregroundStyle(Theme.Colors.secondaryText)
                                .lineLimit(1)
                            Spacer()
                            Text(error.entryCount == 1 ? "1 entry" : "\(error.entryCount) entries")
                                .font(Theme.Fonts.meta)
                                .foregroundStyle(Theme.Colors.primaryText)
                        }
                    }
                }
            }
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
        defer { isLoading = false }
        guard let since = Calendar.current.date(byAdding: .weekOfYear, value: -Self.weeksShown, to: .now) else { return }
        do {
            async let fetchedEvents = services.errorEvents.fetchEvents(since: since)
            async let recent = services.entries.fetchRecent(limit: Self.minimumEntries)
            let (loadedEvents, recentEntries) = try await (fetchedEvents, recent)
            events = loadedEvents
            entryCount = recentEntries.count
        } catch {
            events = []
        }
    }
}

#Preview {
    TrendsView()
}
