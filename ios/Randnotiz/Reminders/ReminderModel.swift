import Foundation
import Observation

/// The daily writing reminder (plan section 7.1).
///
/// The choice lives in `UserDefaults` on this phone, which schedules local notifications
/// from it. A copy of the time goes to `profiles.reminder_time`, so it comes back after
/// signing in again.
@MainActor
@Observable
final class ReminderModel {
    private(set) var isOn: Bool
    private(set) var time: ReminderTime
    /// iOS doesn't let the app send notifications. The reminder starts working by
    /// itself once the user allows them in the system settings.
    private(set) var isBlocked = false
    /// The user hasn't decided about reminders yet, so Today may offer one.
    private(set) var offersReminder: Bool

    private enum Key {
        static let isOn = "reminder.isOn"
        static let time = "reminder.time"
        static let answered = "reminder.answered"
        static let lastEntryDay = "reminder.lastEntryDay"
        static let needsSync = "reminder.needsSync"
        static let all = [isOn, time, answered, lastEntryDay, needsSync]
    }

    private let center: any ReminderCenter
    private let profiles: any ProfileRepository
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    /// The system prompt is open. It makes the app inactive and active again, which calls `refresh`.
    private var isAsking = false
    /// The last queued update. Updates run one after another, so an older one can't win.
    private var update: Task<Void, Never>?

    init(
        center: any ReminderCenter = SystemReminderCenter(),
        profiles: any ProfileRepository,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.center = center
        self.profiles = profiles
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        isOn = defaults.bool(forKey: Key.isOn)
        time = defaults.string(forKey: Key.time).flatMap(ReminderTime.init(string:)) ?? .evening
        offersReminder = !defaults.bool(forKey: Key.answered)
    }

    /// Call when the signed-in app appears and each time it becomes active.
    func refresh() async {
        if !defaults.bool(forKey: Key.answered) { await restore() }
        await apply()
    }

    func setOn(_ on: Bool) async {
        isOn = on
        if !on { isBlocked = false }
        store()
        // Asked here, when the user wants a reminder, and never at launch.
        if on {
            isAsking = true
            _ = await center.requestPermission()
            isAsking = false
        }
        await apply()
    }

    func setTime(_ time: ReminderTime) async {
        guard time != self.time else { return }
        self.time = time
        store()
        await apply()
    }

    func declineOffer() {
        offersReminder = false
        defaults.set(true, forKey: Key.answered)
    }

    /// Today needs no reminder any more once it has an entry.
    func entryWritten(on day: Date) async {
        let string = PostgresDates.dayString(from: day, calendar: calendar)
        guard defaults.string(forKey: Key.lastEntryDay) != string else { return }
        defaults.set(string, forKey: Key.lastEntryDay)
        await apply()
    }

    /// Forgets the choice on this phone, so the next account doesn't get it.
    /// The profile keeps the time for when the user comes back.
    func signedOut() async {
        Key.all.forEach(defaults.removeObject(forKey:))
        isOn = false
        time = .evening
        isBlocked = false
        offersReminder = true
        await apply()
    }

    // MARK: Private

    private func store() {
        offersReminder = false
        defaults.set(true, forKey: Key.answered)
        defaults.set(isOn, forKey: Key.isOn)
        defaults.set(time.string, forKey: Key.time)
        defaults.set(true, forKey: Key.needsSync)
    }

    /// Takes over the time from the profile, after signing in or on a new phone.
    /// Without permission on this phone only the time is filled in.
    private func restore() async {
        guard let saved = try? await profiles.reminderTime() else { return }
        let allowed = await center.permission() == .allowed
        // The user may have decided, or signed out, in the meantime.
        guard !defaults.bool(forKey: Key.answered) else { return }
        time = saved
        guard allowed else { return }
        isOn = true
        store()
        defaults.set(false, forKey: Key.needsSync)
    }

    private func apply() async {
        let previous = update
        let task = Task {
            await previous?.value
            await schedule()
            await sync()
        }
        update = task
        await task.value
    }

    private func schedule() async {
        let permission = await center.permission()
        // A backup restored on a new phone brings the switch but not the permission.
        if isOn, permission == .notAsked, !isAsking {
            isOn = false
            defaults.set(false, forKey: Key.isOn)
        }
        isBlocked = isOn && permission == .denied
        await center.replaceAll(with: isOn && permission == .allowed ? notifications() : [])
    }

    private func notifications() -> [ReminderNotification] {
        let today = PostgresDates.dayString(from: now(), calendar: calendar)
        let language = AppLanguage.current(in: defaults)
        return ReminderPlan.fireDates(
            at: time,
            wroteToday: defaults.string(forKey: Key.lastEntryDay) == today,
            now: now(),
            calendar: calendar
        ).map { date in
            ReminderNotification(
                id: "reminder-\(PostgresDates.dayString(from: date, calendar: calendar))",
                components: calendar.dateComponents([.era, .year, .month, .day, .hour, .minute], from: date),
                // German in every interface language, like the placeholder in Today.
                title: "Wie war dein Tag?",
                body: language.localized("A few sentences in German are enough.")
            )
        }
    }

    /// A failed call is repeated the next time the app becomes active.
    private func sync() async {
        guard defaults.bool(forKey: Key.needsSync) else { return }
        let value = isOn ? time : nil
        do {
            try await profiles.setReminderTime(value)
            if value == (isOn ? time : nil) { defaults.set(false, forKey: Key.needsSync) }
        } catch {}
    }
}
