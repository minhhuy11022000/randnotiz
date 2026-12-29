import SwiftUI

struct RootTabView: View {
    enum Tab: Hashable {
        case today, calendar, practice, trends, settings
    }

    @Environment(\.reminders) private var reminders
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()
    @State private var tab = Tab.today
    /// Goes up with every tapped reminder, which opens Today.
    var reminderTaps = 0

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
        .onChange(of: reminderTaps) { tab = .today }
        .task(id: scenePhase) {
            if scenePhase == .active { await reminders?.refresh() }
        }
        // Waiting reminders carry their text, so write them again in the new language.
        .onChange(of: language) {
            Task { await reminders?.refresh() }
        }
    }
}

#Preview {
    RootTabView()
}
