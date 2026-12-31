import SwiftUI

/// A tapped reminder. The id tells two taps on the same kind apart.
struct ReminderTap: Equatable {
    let id = UUID()
    let kind: ReminderKind
}

struct RootTabView: View {
    enum Tab: Hashable {
        case today, calendar, practice, trends, settings
    }

    @Environment(\.writingReminder) private var writingReminder
    @Environment(\.practiceReminder) private var practiceReminder
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()
    @State private var tab = Tab.today
    /// Opens the tab it is about.
    var reminderTap: ReminderTap?

    var body: some View {
        TabView(selection: $tab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "pencil") }
                .tag(Tab.today)
            CalendarView()
                .tabItem { Label("Calendar", systemImage: "calendar") }
                .tag(Tab.calendar)
            PracticeView()
                .tabItem { Label("Practice", systemImage: "graduationcap") }
                .tag(Tab.practice)
            TrendsView()
                .tabItem { Label("Trends", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(Tab.trends)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .tint(Theme.Colors.accent)
        // Initial, because a tap can also start the app.
        .onChange(of: reminderTap, initial: true) {
            switch reminderTap?.kind {
            case .writing: tab = .today
            case .practice: tab = .practice
            case nil: break
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await refreshReminders() }
        }
        // Waiting reminders carry their text, so write them again in the new language.
        .onChange(of: language) {
            Task { await refreshReminders() }
        }
    }

    private func refreshReminders() async {
        await writingReminder?.refresh()
        await practiceReminder?.refresh()
    }
}

#Preview {
    RootTabView()
}
