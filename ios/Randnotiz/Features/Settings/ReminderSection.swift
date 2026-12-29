import SwiftUI

/// F2. The daily reminder: on or off, and the time.
struct ReminderSection: View {
    let model: ReminderModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Toggle("Daily reminder", isOn: Binding(
                get: { model.isOn },
                set: { on in Task { await model.setOn(on) } }
            ))
            if model.isOn {
                DatePicker("Time", selection: Binding(
                    get: { model.time.date(on: .now, calendar: .current) },
                    set: { date in Task { await model.setTime(ReminderTime(date: date, calendar: .current)) } }
                ), displayedComponents: .hourAndMinute)
            }
            if model.isBlocked {
                Text("Notifications are turned off for Randnotiz, so no reminder can arrive.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.primaryText)
                Button("Open iPhone settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("A gentle nudge to write, only on days without an entry.")
        }
    }
}
