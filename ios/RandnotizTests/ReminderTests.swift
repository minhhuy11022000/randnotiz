import Foundation
import Testing
@testable import Randnotiz

/// A clock the test can move.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date

    init(_ date: Date) { self.date = date }

    var now: Date {
        get { lock.withLock { date } }
        set { lock.withLock { date = newValue } }
    }
}

private actor FakeCenter: ReminderCenter {
    private var status: ReminderPermission
    private let answer: ReminderPermission
    private(set) var waiting: [ReminderNotification] = []
    private(set) var requests = 0

    init(_ status: ReminderPermission = .notAsked, answer: ReminderPermission = .allowed) {
        self.status = status
        self.answer = answer
    }

    func setStatus(_ status: ReminderPermission) { self.status = status }

    func permission() -> ReminderPermission { status }

    func requestPermission() -> Bool {
        requests += 1
        if status == .notAsked { status = answer }
        return status == .allowed
    }

    func replaceAll(_ kind: ReminderKind, with notifications: [ReminderNotification]) {
        waiting = waiting.filter { !$0.id.hasPrefix(kind.idPrefix) } + notifications
    }
}

private actor FakeProfile: ProfileRepository {
    private(set) var time: ReminderTime?
    private var fails = false

    init(time: ReminderTime? = nil) { self.time = time }

    func setFails(_ fails: Bool) { self.fails = fails }

    func privacyAcceptedAt() -> Date? { nil }
    func acceptPrivacyNotice() {}

    func reminderTime() throws -> ReminderTime? {
        if fails { throw RandnotizError.network }
        return time
    }

    func setReminderTime(_ time: ReminderTime?) throws {
        if fails { throw RandnotizError.network }
        self.time = time
    }
}

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    berlin.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
}

struct ReminderPlanTests {
    @Test func readsAndWritesTimes() {
        #expect(ReminderTime(string: "20:05") == ReminderTime(hour: 20, minute: 5))
        #expect(ReminderTime(string: "07:30:00") == ReminderTime(hour: 7, minute: 30))
        #expect(ReminderTime(hour: 7, minute: 5).string == "07:05")
        for text in ["", "20", "25:00", "20:60", "ab:cd"] {
            #expect(ReminderTime(string: text) == nil)
        }
    }

    @Test func startsTodayWhenNothingIsWritten() {
        let dates = ReminderPlan.fireDates(at: .evening, doneToday: false, now: date(11, 9, 8), calendar: berlin)
        #expect(dates.count == 30)
        #expect(dates.first == date(11, 9, 20))
        #expect(dates.last == date(12, 8, 20))
    }

    @Test func skipsTodayWhenWrittenOrPast() {
        let written = ReminderPlan.fireDates(at: .evening, doneToday: true, now: date(11, 9, 8), calendar: berlin)
        #expect(written.first == date(11, 10, 20))
        let past = ReminderPlan.fireDates(at: .evening, doneToday: false, now: date(11, 9, 20), calendar: berlin)
        #expect(past.first == date(11, 10, 20))
    }

    /// Germany leaves summer time on 25 October 2026.
    @Test func keepsTheClockTimeWhenTheClocksChange() {
        let dates = ReminderPlan.fireDates(at: .evening, doneToday: false, now: date(10, 23, 8), calendar: berlin)
        #expect(dates.allSatisfy { berlin.component(.hour, from: $0) == 20 })
        #expect(Set(dates.map { berlin.startOfDay(for: $0) }).count == 30)
    }
}

struct WritingPromptTests {
    @Test func everyQuestionComesUpBeforeOneRepeats() {
        let count = WritingPrompt.all.count
        // Across the end of summer time and of the year.
        let days = (0..<count * 5).map { berlin.date(byAdding: .day, value: $0, to: date(10, 1, 20))! }
        let questions = days.map { WritingPrompt.of($0, calendar: berlin).question }
        for start in 0...(questions.count - count) {
            #expect(Set(questions[start..<start + count]).count == count)
        }
    }

    @Test func staysTheSameAllDay() {
        let morning = WritingPrompt.of(date(11, 9, 0), calendar: berlin)
        #expect(WritingPrompt.of(date(11, 9, 23, 59), calendar: berlin) == morning)
        #expect(WritingPrompt.of(date(11, 10, 0), calendar: berlin) != morning)
    }

    @Test func everyInvitationIsTranslated() {
        for prompt in WritingPrompt.all {
            for language in [AppLanguage.german, .vietnamese] {
                #expect(language.localized(prompt.invitation) != prompt.invitation)
            }
        }
        let practice = PracticeReminderText.general.map(\.body)
            + PracticeReminderText.phraseBodies + PracticeReminderText.caseBodies
        for body in practice {
            for language in [AppLanguage.german, .vietnamese] {
                #expect(language.localized(body) != body)
            }
        }
    }
}

struct PracticeReminderTextTests {
    private let phrase = MissedWord(PracticePair(topic: .verbAccusative, preposition: "auf", verbPhrase: "warten auf"))
    private let word = MissedWord(PracticePair(topic: .caseDative, preposition: "mit", verbPhrase: nil))

    private func texts(_ missed: [MissedWord], days: Int) -> [PracticeReminderText] {
        (0..<days).map {
            PracticeReminderText.of(
                berlin.date(byAdding: .day, value: $0, to: date(11, 9, 12))!, missed: missed, calendar: berlin
            )
        }
    }

    @Test func asksWithoutGivingTheAnswerAway() {
        #expect(phrase.question == "warten + ?")
        #expect(word.question == "mit + welcher Fall?")
    }

    @Test func missedWordsComeOnTwoOfThreeDays() {
        let titles = texts([phrase, word], days: 30).map(\.title)
        #expect(titles.count { $0 == phrase.question } == 10)
        #expect(titles.count { $0 == word.question } == 10)
    }

    @Test func withoutMissedWordsNoLineRepeatsWithinAWeek() {
        let count = PracticeReminderText.general.count
        #expect(Set(texts([], days: count).map(\.title)).count == count)
    }
}

@MainActor
struct ReminderModelTests {
    private let defaults = UserDefaults(suiteName: "ReminderModelTests.\(UUID().uuidString)")!
    private let clock = TestClock(date(11, 9, 8))

    private func makeModel(_ center: FakeCenter, _ profile: FakeProfile = FakeProfile()) -> ReminderModel {
        let clock = clock
        return ReminderModel(.writing(profile), center: center, defaults: defaults, calendar: berlin, now: { clock.now })
    }

    @Test func nothingHappensUntilTheUserDecides() async {
        let center = FakeCenter()
        let model = makeModel(center)
        await model.refresh()
        #expect(!model.isOn)
        #expect(model.offersReminder)
        #expect(await center.requests == 0)
        #expect(await center.waiting.isEmpty)
    }

    @Test func turningOnAsksSchedulesAndSavesTheTime() async {
        let center = FakeCenter(), profile = FakeProfile()
        let model = makeModel(center, profile)
        await model.setOn(true)
        #expect(model.isOn && !model.isBlocked && !model.offersReminder)
        #expect(await center.requests == 1)
        #expect(await center.waiting.count == 30)
        #expect(await center.waiting.first?.id == "reminder-2026-11-09")
        #expect(await center.waiting.first?.components.timeZone == nil)
        #expect(await profile.time == .evening)
        let waiting = await center.waiting
        #expect(waiting.first?.title == WritingPrompt.of(date(11, 9, 20), calendar: berlin).question)
        #expect(waiting[0].title != waiting[1].title)
        // The choice survives a restart.
        #expect(makeModel(center, profile).isOn)
    }

    @Test func turningOffRemovesEverything() async {
        let center = FakeCenter(), profile = FakeProfile()
        let model = makeModel(center, profile)
        await model.setOn(true)
        await model.setOn(false)
        #expect(await center.waiting.isEmpty)
        #expect(await profile.time == nil)
        #expect(!model.offersReminder)
    }

    @Test func aNewTimeReplacesTheOldOne() async {
        let center = FakeCenter(), profile = FakeProfile()
        let model = makeModel(center, profile)
        await model.setOn(true)
        await model.setTime(ReminderTime(hour: 7, minute: 30))
        // 7:30 is already past at 8:00.
        #expect(await center.waiting.first?.id == "reminder-2026-11-10")
        #expect(await center.waiting.first?.components.hour == 7)
        #expect(await profile.time == ReminderTime(hour: 7, minute: 30))
    }

    @Test func writingCancelsTodayOnly() async {
        let center = FakeCenter()
        let model = makeModel(center)
        await model.setOn(true)
        await model.markDone(on: date(11, 9, 0))
        #expect(await center.waiting.first?.id == "reminder-2026-11-10")
        clock.now = date(11, 10, 8)
        await model.refresh()
        #expect(await center.waiting.first?.id == "reminder-2026-11-10")
        #expect(await center.waiting.count == 30)
    }

    @Test func deniedPermissionIsShownAndRecovers() async {
        let center = FakeCenter(answer: .denied)
        let model = makeModel(center)
        await model.setOn(true)
        #expect(model.isOn && model.isBlocked)
        #expect(await center.waiting.isEmpty)
        await center.setStatus(.allowed)
        await model.refresh()
        #expect(!model.isBlocked)
        #expect(await center.waiting.count == 30)
    }

    @Test func aFailedSaveIsRepeated() async {
        let center = FakeCenter(), profile = FakeProfile()
        await profile.setFails(true)
        let model = makeModel(center, profile)
        await model.setOn(true)
        #expect(await center.waiting.count == 30)
        #expect(await profile.time == nil)
        await profile.setFails(false)
        await model.refresh()
        #expect(await profile.time == .evening)
    }

    @Test func signingOutClearsThePhoneAndSigningInRestores() async {
        let center = FakeCenter(), profile = FakeProfile()
        let model = makeModel(center, profile)
        await model.setOn(true)
        await model.setTime(ReminderTime(hour: 21, minute: 15))
        await model.signedOut()
        #expect(!model.isOn)
        #expect(await center.waiting.isEmpty)
        #expect(await profile.time == ReminderTime(hour: 21, minute: 15))

        await model.refresh()
        #expect(model.isOn && !model.offersReminder)
        #expect(model.time == ReminderTime(hour: 21, minute: 15))
        #expect(await center.waiting.count == 30)
    }

    @Test func aNewPhoneOnlyFillsInTheTime() async {
        let center = FakeCenter()
        let model = makeModel(center, FakeProfile(time: ReminderTime(hour: 6, minute: 45)))
        await model.refresh()
        #expect(!model.isOn && model.offersReminder)
        #expect(model.time == ReminderTime(hour: 6, minute: 45))
        #expect(await center.requests == 0)
    }

    @Test func decliningTheOfferIsRemembered() {
        let center = FakeCenter()
        makeModel(center).declineOffer()
        #expect(!makeModel(center).offersReminder)
    }
}

struct ReminderRowTests {
    @Test func turningOffSendsNull() throws {
        let row = ProfileReminderUpsert(userID: UUID(), reminderTime: nil)
        let object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(row)) as? [String: Any])
        #expect(Set(object.keys) == ["user_id", "reminder_time"])
        #expect(object["reminder_time"] is NSNull)
    }

    @Test func readsThePostgresTime() throws {
        let row = try JSONDecoder().decode(ProfileReminderRow.self, from: Data(#"{"reminder_time": "20:00:00"}"#.utf8))
        #expect(row.reminderTime.flatMap(ReminderTime.init(string:)) == .evening)
    }
}

@MainActor
struct PracticeReminderModelTests {
    private let defaults = UserDefaults(suiteName: "PracticeReminderModelTests.\(UUID().uuidString)")!

    @Test func practiceAndWritingDoNotTouchEachOther() async {
        let center = FakeCenter()
        let now = date(11, 9, 8)
        let writing = ReminderModel(.writing(FakeProfile()), center: center, defaults: defaults, calendar: berlin, now: { now })
        let backend = MockBackend(options: .init(latency: .zero), seeded: false, calendar: berlin, now: { now })
        let practice = ReminderModel(.practice(backend), center: center, defaults: defaults, calendar: berlin, now: { now })
        await writing.setOn(true)
        #expect(practice.offersReminder)
        await practice.setOn(true)
        // iOS keeps at most 64.
        #expect(await center.waiting.count == 60)
        #expect(practice.time == ReminderTime(hour: 12, minute: 30))

        await practice.markDone(on: now)
        #expect(practice.isDoneToday && !writing.isDoneToday)
        #expect(await center.waiting.contains { $0.id == "reminder-2026-11-09" })
        #expect(await !center.waiting.contains { $0.id == "practice-2026-11-09" })

        await writing.setOn(false)
        #expect(await center.waiting.count == 29)
        #expect(await center.waiting.allSatisfy { ReminderKind(notificationID: $0.id) == .practice })
    }

    @Test func asksForMissedWordsAndSkipsAPractisedDay() async throws {
        let center = FakeCenter()
        let now = Date.now
        let backend = MockBackend(options: .init(latency: .zero), seeded: false)
        let question = try #require(MockPracticeData.questions.first { $0.verbPhrase != nil })
        try await backend.saveAnswers([PracticeAnswer(
            id: UUID(), questionID: question.id, roundID: UUID(),
            chosenPreposition: "falsch", chosenDeterminer: question.determiner,
            prepositionCorrect: false, determinerCorrect: true, isRetry: false, answeredAt: now
        )])
        let model = ReminderModel(.practice(backend), center: center, defaults: defaults, calendar: .current, now: { now })
        await model.setOn(true)
        #expect(model.isDoneToday)
        let asked = MissedWord(PracticePair(
            topic: question.topic, preposition: question.preposition, verbPhrase: question.verbPhrase
        )).question
        #expect(await center.waiting.contains { $0.title == asked })

        await model.signedOut()
        #expect(await center.waiting.isEmpty)
        #expect(!model.isDoneToday && model.offersReminder)
    }
}
