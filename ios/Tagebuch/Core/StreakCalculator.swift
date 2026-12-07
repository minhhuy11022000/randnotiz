import Foundation

enum StreakCalculator {
    /// Consecutive calendar days with a saved entry, counted in `calendar`'s timezone.
    ///
    /// The streak ends today if there is an entry today. If there is no entry today
    /// yet, it ends yesterday, so the streak does not drop to zero in the morning
    /// before the user has written. Missing a whole day resets it to zero.
    static func currentStreak(entryDates: [Date], now: Date = .now, calendar: Calendar = .current) -> Int {
        let days = Set(entryDates.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)

        guard var day = days.contains(today)
            ? today
            : calendar.date(byAdding: .day, value: -1, to: today)
        else { return 0 }

        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}
