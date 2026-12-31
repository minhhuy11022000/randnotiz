import Foundation

/// The app's reminders. Each has its own switch and time.
enum ReminderKind: CaseIterable, Sendable {
    case writing
    case practice

    /// Starts the id of every notification of this kind.
    var idPrefix: String {
        switch self {
        case .writing: "reminder-"
        case .practice: "practice-"
        }
    }

    /// Practice comes in the lunch break, well apart from writing in the evening.
    var defaultTime: ReminderTime {
        switch self {
        case .writing: .evening
        case .practice: ReminderTime(hour: 12, minute: 30)
        }
    }

    init?(notificationID: String) {
        guard let kind = Self.allCases.first(where: { notificationID.hasPrefix($0.idPrefix) }) else { return nil }
        self = kind
    }
}

/// The time of day of the reminder, in whatever time zone the phone is in.
struct ReminderTime: Equatable, Sendable {
    let hour: Int
    let minute: Int

    static let evening = ReminderTime(hour: 20, minute: 0)

    init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    /// Reads "20:00", or "20:00:00" as Postgres returns a `time`.
    init?(string: String) {
        let parts = string.split(separator: ":").map { Int($0) }
        guard parts.count >= 2, let hour = parts[0], let minute = parts[1],
              (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
        self.init(hour: hour, minute: minute)
    }

    init(date: Date, calendar: Calendar) {
        self.init(hour: calendar.component(.hour, from: date), minute: calendar.component(.minute, from: date))
    }

    var string: String { String(format: "%02d:%02d", hour, minute) }

    /// This time on the day of `date`.
    func date(on date: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
    }
}

/// Which days get a reminder.
///
/// A repeating notification can't skip a single day, so each day gets its own. The
/// list is renewed whenever the app opens and after an entry or a practice round. After `dayCount`
/// days without opening the app the reminders stop, rather than nag forever.
enum ReminderPlan {
    /// iOS keeps at most 64 waiting notifications per app, and there are two reminders.
    static let dayCount = 30

    /// The fire dates from now on. Today is left out once the user has written or practised, or the time has passed.
    static func fireDates(
        at time: ReminderTime,
        doneToday: Bool,
        now: Date,
        calendar: Calendar
    ) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<dayCount).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let date = time.date(on: day, calendar: calendar)
            if offset == 0, doneToday || date <= now { return nil }
            return date
        }
    }
}
