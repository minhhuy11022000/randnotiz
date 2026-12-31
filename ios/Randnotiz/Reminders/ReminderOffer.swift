import SwiftUI

/// Offers a daily reminder once: in Today after a saved entry, in Practice after a round.
struct ReminderOffer: View {
    let model: ReminderModel

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.kind == .writing ? "Want a daily reminder to write?" : "Want a daily reminder to practise?")
                    .font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                    .foregroundStyle(Theme.Colors.primaryText)
                Text(model.kind == .writing
                    ? "It comes only on days without an entry. You can change the time in Settings."
                    : "It asks for words you missed, only on days without practice. You can change the time in Settings.")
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
