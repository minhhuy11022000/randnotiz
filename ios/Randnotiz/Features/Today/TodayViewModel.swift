import Foundation
import Observation

@MainActor
@Observable
final class TodayViewModel {
    enum Phase: Equatable {
        case loading
        /// Empty, typing and ready-to-save are all `editing`; the view derives them from the text.
        case editing
        case saving
        case saved(Entry)
    }

    var text = "" {
        didSet { persistDraft() }
    }
    private(set) var inputMethod: InputMethod = .typed
    private(set) var phase: Phase = .loading
    private(set) var streak = 0
    var errorMessage: String?
    /// Set after a successful save. The view presents the correction screen for it.
    var entryToReview: Entry?

    private let entries: any EntryRepository
    private let draftStore: DraftStore
    /// The saved entry being edited, so Cancel can restore it.
    private var editingEntry: Entry?
    /// Days with a saved entry, for the streak.
    private var entryDates: [Date] = []
    /// The day on screen. iOS can keep the app alive overnight.
    private var loadedDay: Date?
    private let calendar: Calendar
    private let now: () -> Date

    init(
        entries: any EntryRepository,
        draftStore: DraftStore = DraftStore(),
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.calendar = calendar
        self.now = now
        self.entries = entries
        self.draftStore = draftStore
    }

    /// The latest day with an entry, for the reminder.
    var lastEntryDay: Date? { entryDates.max() }

    var wordCount: Int { WordCounter.count(text) }

    var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var canSave: Bool { phase == .editing && !isEmpty }

    var isEditingSavedEntry: Bool { editingEntry != nil }

    /// Call when the app becomes active. On a new day it starts a new page; unsaved text stays.
    func refreshForNewDay() async {
        guard let loadedDay, phase != .loading, phase != .saving,
              !calendar.isDate(loadedDay, inSameDayAs: now()) else { return }
        phase = .loading
        editingEntry = nil
        errorMessage = nil
        text = ""
        inputMethod = .typed
        await load()
    }

    func load() async {
        loadedDay = now()
        // Restore the draft first so the text is visible while the network call runs.
        let draft = draftStore.load()
        if let draft {
            text = draft.text
            inputMethod = draft.inputMethod
        }
        do {
            async let today = entries.fetchToday()
            async let days = entries.fetchEntryDays()
            let (todayEntry, entryDays) = try await (today, days)
            entryDates = entryDays
            streak = StreakCalculator.currentStreak(entryDates: entryDates, now: now(), calendar: calendar)
            if let todayEntry, draft == nil {
                show(saved: todayEntry)
            } else {
                // An unsaved draft wins over the saved entry, so no typing is lost.
                editingEntry = todayEntry
                phase = .editing
            }
        } catch {
            phase = .editing
        }
    }

    func save() async {
        guard canSave else { return }
        phase = .saving
        errorMessage = nil
        do {
            let entry = try await entries.save(text: text, inputMethod: inputMethod)
            draftStore.clear()
            entryDates.append(entry.entryDate)
            streak = StreakCalculator.currentStreak(entryDates: entryDates, now: now(), calendar: calendar)
            show(saved: entry)
            entryToReview = entry
        } catch {
            // Keep the text on screen. Never lose what the user wrote.
            phase = .editing
            errorMessage = (error as? RandnotizError)?.errorDescription ?? RandnotizError.network.errorDescription
        }
    }

    func startEditing() {
        guard case .saved(let entry) = phase else { return }
        editingEntry = entry
        phase = .editing
    }

    func cancelEditing() {
        guard let editingEntry else { return }
        draftStore.clear()
        errorMessage = nil
        show(saved: editingEntry)
    }

    private func show(saved entry: Entry) {
        editingEntry = nil
        phase = .saved(entry)
        // Set after the phase change, so saved text is not written back as a draft.
        text = entry.originalText
        inputMethod = entry.inputMethod
    }

    private func persistDraft() {
        guard phase == .editing else { return }
        draftStore.save(.init(text: text, inputMethod: inputMethod))
    }
}
