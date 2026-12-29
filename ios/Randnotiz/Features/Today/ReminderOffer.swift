import SwiftUI

/// Offers the daily reminder once, after the first saved entry.
struct ReminderOffer: View {
    let model: ReminderModel

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("Want a daily reminder to write?")
                    .font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                    .foregroundStyle(Theme.Colors.primaryText)
                Text("It comes only on days without an entry. You can change the time in Settings.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 24) {
                    Button {
                        Task { await model.setOn(true) }
                    } label: {
                        Text("Remind me at \(Text(timeToday, format: .dateTime.hour().minute()))")
                    }
                    .foregroundStyle(Theme.Colors.accent)
                    Button("Not now") { model.declineOffer() }
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .font(Theme.Fonts.sans(16, .medium, relativeTo: .body))
                .buttonStyle(.plain)
                .frame(minHeight: 44)
            }
        }
    }

    private var timeToday: Date { model.time.date(on: .now, calendar: .current) }
}
