import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "pencil") }
            CalendarView()
                .tabItem { Label("Calendar", systemImage: "calendar") }
            PracticeView()
                .tabItem { Label("Practice", systemImage: "graduationcap") }
            TrendsView()
                .tabItem { Label("Trends", systemImage: "chart.line.uptrend.xyaxis") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(Theme.Colors.accent)
    }
}

#Preview {
    RootTabView()
}
