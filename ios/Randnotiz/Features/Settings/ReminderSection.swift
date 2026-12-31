import SwiftUI

/// F2. The reminders to write and to practise: each on or off, with its own time.
struct ReminderSection: View {
    let writing: ReminderModel
    let practice: ReminderModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            ReminderRows(title: "Reminder to write", model: writing)
            ReminderRows(title: "Reminder to practise", model: practice)
            if writing.isBlocked || practice.isBlocked {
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
            Text("They come only on days when you haven't written or practised yet.")
        }
    }
}

private struct ReminderRows: View {
    let title: LocalizedStringKey
    let model: ReminderModel

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { model.isOn },
            set: { on in Task { await model.setOn(on) } }
        ))
        if model.isOn {
            DatePicker("Time", selection: Binding(
                get: { model.time.date(on: .now, calendar: .current) },
                set: { date in Task { await model.setTime(ReminderTime(date: date, calendar: .current)) } }
            ), displayedComponents: .hourAndMinute)
        }
    }
}
