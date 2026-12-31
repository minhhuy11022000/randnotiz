import Foundation
import Observation

/// One daily reminder: to write (plan section 7.1) or to practise.
///
/// The choice lives in `UserDefaults` on this phone, which schedules local notifications
/// from it. A copy of the writing time goes to `profiles.reminder_time`, so it comes back
/// after signing in again. The practice reminder is only on this phone.
@MainActor
@Observable
final class ReminderModel {
    /// What the reminder is for, with the data it needs.
    enum Purpose {
        case writing(any ProfileRepository)
        case practice(any PracticeRepository)
    }

    let kind: ReminderKind
    private(set) var isOn: Bool
    private(set) var time: ReminderTime
    /// iOS doesn't let the app send notifications. The reminder starts working by
    /// itself once the user allows them in the system settings.
    private(set) var isBlocked = false
    /// The user hasn't decided about this reminder yet, so the app may offer it.
    private(set) var offersReminder: Bool
    /// The latest day with an entry, or with a practice answer.
    private var lastDoneDay: String?

    private struct Keys {
        let isOn, time, answered, lastDoneDay, needsSync, missedWords: String

        init(_ kind: ReminderKind) {
            let prefix = switch kind {
            case .writing: "reminder."
            case .practice: "reminder.practice."
            }
            isOn = prefix + "isOn"
            time = prefix + "time"
            answered = prefix + "answered"
            lastDoneDay = prefix + "lastEntryDay"
            needsSync = prefix + "needsSync"
            missedWords = prefix + "missedWords"
        }

        var all: [String] { [isOn, time, answered, lastDoneDay, needsSync, missedWords] }
    }

    private let purpose: Purpose
    private let keys: Keys
    private let center: any ReminderCenter
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    /// The system prompt is open. It makes the app inactive and active again, which calls `refresh`.
    private var isAsking = false
    /// The last queued update. Updates run one after another, so an older one can't win.
    private var update: Task<Void, Never>?

    init(
        _ purpose: Purpose,
        center: any ReminderCenter = SystemReminderCenter(),
        defaults: UserDefaults = .standard,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        let kind: ReminderKind = switch purpose {
        case .writing: .writing
        case .practice: .practice
        }
        let keys = Keys(kind)
        self.purpose = purpose
        self.kind = kind
        self.keys = keys
        self.center = center
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        isOn = defaults.bool(forKey: keys.isOn)
        time = defaults.string(forKey: keys.time).flatMap(ReminderTime.init(string:)) ?? kind.defaultTime
        offersReminder = !defaults.bool(forKey: keys.answered)
        lastDoneDay = defaults.string(forKey: keys.lastDoneDay)
    }

    var isDoneToday: Bool { lastDoneDay == dayString(now()) }

    /// Call when the signed-in app appears and each time it becomes active.
    func refresh() async {
        if !defaults.bool(forKey: keys.answered) { await restore() }
        await apply()
        await updateMissedWords()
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
        await updateMissedWords()
    }

    func setTime(_ time: ReminderTime) async {
        guard time != self.time else { return }
        self.time = time
        store()
        await apply()
    }

    func declineOffer() {
        offersReminder = false
        defaults.set(true, forKey: keys.answered)
    }

    /// The user wrote or practised on `day`, so that day needs no reminder any more.
    func markDone(on day: Date) async {
        let string = dayString(day)
        guard lastDoneDay != string else { return }
        lastDoneDay = string
        defaults.set(string, forKey: keys.lastDoneDay)
        await apply()
    }

    /// Forgets the choice on this phone, so the next account doesn't get it.
    /// The profile keeps the writing time for when the user comes back.
    func signedOut() async {
        keys.all.forEach(defaults.removeObject(forKey:))
        isOn = false
        time = kind.defaultTime
        isBlocked = false
        offersReminder = true
        lastDoneDay = nil
        await apply()
    }

    // MARK: Private

    private func dayString(_ date: Date) -> String { PostgresDates.dayString(from: date, calendar: calendar) }

    private func store() {
        offersReminder = false
        defaults.set(true, forKey: keys.answered)
        defaults.set(isOn, forKey: keys.isOn)
        defaults.set(time.string, forKey: keys.time)
        defaults.set(true, forKey: keys.needsSync)
    }

    /// Takes over the time from the profile, after signing in or on a new phone.
    /// Without permission on this phone only the time is filled in.
    private func restore() async {
        guard case .writing(let profiles) = purpose, let saved = try? await profiles.reminderTime() else { return }
        let allowed = await center.permission() == .allowed
        // The user may have decided, or signed out, in the meantime.
        guard !defaults.bool(forKey: keys.answered) else { return }
        time = saved
        guard allowed else { return }
        isOn = true
        store()
        defaults.set(false, forKey: keys.needsSync)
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
            defaults.set(false, forKey: keys.isOn)
        }
        isBlocked = isOn && permission == .denied
        await center.replaceAll(kind, with: isOn && permission == .allowed ? notifications() : [])
    }

    private func notifications() -> [ReminderNotification] {
        let language = AppLanguage.current(in: defaults)
        let missed = missedWords
        return ReminderPlan.fireDates(at: time, doneToday: isDoneToday, now: now(), calendar: calendar).map { date in
            let title, body: String
            switch kind {
            case .writing:
                let prompt = WritingPrompt.of(date, calendar: calendar)
                (title, body) = (prompt.question, prompt.invitation)
            case .practice:
                let text = PracticeReminderText.of(date, missed: missed, calendar: calendar)
                (title, body) = (text.title, text.body)
            }
            return ReminderNotification(
                id: kind.idPrefix + dayString(date),
                components: calendar.dateComponents([.era, .year, .month, .day, .hour, .minute], from: date),
                title: title,
                body: language.localized(body)
            )
        }
    }

    /// A failed call is repeated the next time the app becomes active.
    private func sync() async {
        guard case .writing(let profiles) = purpose, defaults.bool(forKey: keys.needsSync) else { return }
        let value = isOn ? time : nil
        do {
            try await profiles.setReminderTime(value)
            if value == (isOn ? time : nil) { defaults.set(false, forKey: keys.needsSync) }
        } catch {}
    }

    // MARK: Missed words

    private var missedWords: [MissedWord] {
        defaults.data(forKey: keys.missedWords)
            .flatMap { try? JSONDecoder().decode([MissedWord].self, from: $0) } ?? []
    }

    /// Reads the recent practice answers, also those from another phone. Without a
    /// connection the words from last time stay.
    private func updateMissedWords() async {
        guard case .practice(let practice) = purpose, isOn else { return }
        let start = now().addingTimeInterval(-Double(PracticeTrends.windowDays) * 86_400)
        guard let results = try? await practice.practiceResults(since: start) else { return }
        // Turned off or signed out in the meantime.
        guard isOn else { return }
        let words = PracticeTrends.missedPairs(results, now: now())
            .prefix(PracticeReminderText.maxWords)
            .map { MissedWord($0.pair) }
        let changed = words != missedWords
        if changed { defaults.set(try? JSONEncoder().encode(words), forKey: keys.missedWords) }
        if !isDoneToday, let last = results.map(\.answeredAt).max(), dayString(last) == dayString(now()) {
            await markDone(on: last)
        } else if changed {
            await apply()
        }
    }
}
