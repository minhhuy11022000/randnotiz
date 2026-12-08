import Foundation
import Testing
@testable import Randnotiz

/// Cases from plan section 7.2.
struct StreakCalculatorTests {
    private func calendar(_ timeZone: String = "Europe/Berlin") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone)!
        return calendar
    }

    private func date(_ string: String, _ calendar: Calendar) -> Date {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))!
    }

    @Test func noEntries() {
        let cal = calendar()
        #expect(StreakCalculator.currentStreak(entryDates: [], now: date("2026-11-09", cal), calendar: cal) == 0)
    }

    @Test func oneEntryToday() {
        let cal = calendar()
        let today = date("2026-11-09", cal)
        #expect(StreakCalculator.currentStreak(entryDates: [today], now: today, calendar: cal) == 1)
    }

    @Test func streakEndingYesterdayStillCounts() {
        let cal = calendar()
        let dates = ["2026-11-07", "2026-11-08"].map { date($0, cal) }
        #expect(StreakCalculator.currentStreak(entryDates: dates, now: date("2026-11-09", cal), calendar: cal) == 2)
    }

    @Test func gapOfOneDayResets() {
        let cal = calendar()
        let dates = ["2026-11-05", "2026-11-06", "2026-11-08", "2026-11-09"].map { date($0, cal) }
        #expect(StreakCalculator.currentStreak(entryDates: dates, now: date("2026-11-09", cal), calendar: cal) == 2)
    }

    @Test func missedYesterdayAndTodayIsZero() {
        let cal = calendar()
        let dates = ["2026-11-06", "2026-11-07"].map { date($0, cal) }
        #expect(StreakCalculator.currentStreak(entryDates: dates, now: date("2026-11-09", cal), calendar: cal) == 0)
    }

    @Test func acrossMonthBoundary() {
        let cal = calendar()
        let dates = ["2026-10-30", "2026-10-31", "2026-11-01", "2026-11-02"].map { date($0, cal) }
        #expect(StreakCalculator.currentStreak(entryDates: dates, now: date("2026-11-02", cal), calendar: cal) == 4)
    }

    @Test func duplicateEntriesOnOneDayCountOnce() {
        let cal = calendar()
        let today = date("2026-11-09", cal)
        let later = cal.date(byAdding: .hour, value: 5, to: today)!
        #expect(StreakCalculator.currentStreak(entryDates: [today, later], now: later, calendar: cal) == 1)
    }

    /// The same two instants are consecutive days in Berlin, but in Tokyo the second one
    /// is already two days after the first, so the streak breaks.
    @Test func timezoneDecidesTheDay() {
        let berlin = calendar("Europe/Berlin")
        let tokyo = calendar("Asia/Tokyo")
        // Berlin Nov 8 10:00 is Tokyo Nov 8 18:00.
        let morning = berlin.date(from: DateComponents(year: 2026, month: 11, day: 8, hour: 10))!
        // Berlin Nov 9 20:00 is Tokyo Nov 10 04:00.
        let nextEvening = berlin.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 20))!

        #expect(StreakCalculator.currentStreak(entryDates: [morning, nextEvening], now: nextEvening, calendar: berlin) == 2)
        #expect(StreakCalculator.currentStreak(entryDates: [morning, nextEvening], now: nextEvening, calendar: tokyo) == 1)
    }
}
