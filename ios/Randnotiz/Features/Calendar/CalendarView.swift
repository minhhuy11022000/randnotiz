import SwiftUI

/// D1. Month grid with soft markers on days with entries, and the current streak.
struct CalendarView: View {
    @Environment(\.services) private var services
    @Environment(\.calendar) private var calendar

    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    @State private var entriesByDay: [Date: Entry] = [:]
    @State private var streak = 0
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    streakCard
                    monthHeader
                    MonthGrid(month: month, entriesByDay: entriesByDay)
                    if !isLoading && entriesByDay.isEmpty {
                        GentleMessage(
                            systemImage: "book.closed",
                            message: "Your first entry is waiting. Even one sentence counts."
                        )
                    }
                }
                .padding(Theme.Spacing.screen)
            }
            .background(Theme.Colors.background)
            .navigationTitle("Calendar")
            .navigationDestination(for: Entry.self) { entry in
                EntryDetailView(entry: entry)
            }
        }
        .task(id: month) { await load() }
    }

    private var streakCard: some View {
        SurfaceCard {
            HStack(spacing: 14) {
                Image(systemName: "leaf")
                    .font(.title2)
                    .foregroundStyle(Theme.Colors.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(streak == 1 ? "1 day in a row" : "\(streak) days in a row")
                        .font(Theme.Fonts.sectionTitle)
                        .foregroundStyle(Theme.Colors.primaryText)
                    Text(streak == 0 ? "Write today to start a new streak." : "Keep it going, one entry a day.")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            Text(month, format: .dateTime.month(.wide).year())
                .font(Theme.Fonts.headline)
                .foregroundStyle(Theme.Colors.primaryText)
            Spacer()
            Button("Previous month", systemImage: "chevron.left") { shiftMonth(by: -1) }
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
            Button("Next month", systemImage: "chevron.right") { shiftMonth(by: 1) }
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .disabled(isCurrentMonth)
        }
        .tint(Theme.Colors.accent)
    }

    private var isCurrentMonth: Bool {
        calendar.isDate(month, equalTo: .now, toGranularity: .month)
    }

    private func shiftMonth(by value: Int) {
        if let next = calendar.date(byAdding: .month, value: value, to: month) {
            month = next
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return }
        do {
            async let monthEntries = services.entries.fetchEntries(in: interval)
            async let recent = services.entries.fetchRecent(limit: 60)
            let (entries, recentEntries) = try await (monthEntries, recent)
            entriesByDay = Dictionary(entries.map { (calendar.startOfDay(for: $0.entryDate), $0) }) { _, latest in latest }
            streak = StreakCalculator.currentStreak(entryDates: recentEntries.map(\.entryDate), calendar: calendar)
        } catch {
            entriesByDay = [:]
        }
    }
}

private struct MonthGrid: View {
    let month: Date
    let entriesByDay: [Date: Entry]

    @Environment(\.calendar) private var calendar
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(Theme.Fonts.caption)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .frame(maxWidth: .infinity)
            }
            // Negative IDs: the weekday headers in this grid already use 0...6.
            ForEach(-leadingBlanks..<0, id: \.self) { _ in
                Color.clear
                    .frame(height: 44)
            }
            ForEach(days, id: \.self) { day in
                dayCell(day)
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ day: Date) -> some View {
        let number = calendar.component(.day, from: day)
        let isToday = calendar.isDateInToday(day)
        if let entry = entriesByDay[day] {
            NavigationLink(value: entry) {
                DayCell(number: number, hasEntry: true, isToday: isToday)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(day, format: .dateTime.month(.wide).day()))
            .accessibilityHint(Text("Opens this day's entry"))
        } else {
            DayCell(number: number, hasEntry: false, isToday: isToday)
                .accessibilityLabel(Text("\(Text(day, format: .dateTime.month(.wide).day())), no entry"))
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let shift = calendar.firstWeekday - 1
        return Array(symbols[shift...] + symbols[..<shift])
    }

    private var leadingBlanks: Int {
        let weekday = calendar.component(.weekday, from: month)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private var days: [Date] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        return range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
    }
}

private struct DayCell: View {
    let number: Int
    let hasEntry: Bool
    let isToday: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text("\(number)")
                .font(Theme.Fonts.sans(16, isToday ? .semibold : .regular, relativeTo: .body))
                .foregroundStyle(hasEntry || isToday ? Theme.Colors.primaryText : Theme.Colors.secondaryText)
            Circle()
                .fill(hasEntry ? Theme.Colors.accent : .clear)
                .frame(width: 6, height: 6)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                .fill(hasEntry ? Theme.Colors.surface : .clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                .strokeBorder(isToday ? Theme.Colors.accent : .clear, lineWidth: 1)
        )
    }
}

#Preview {
    CalendarView()
}
