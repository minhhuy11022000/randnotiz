import Foundation
import OSLog
import UserNotifications

enum ReminderPermission: Sendable {
    case notAsked
    case allowed
    case denied
}

/// One waiting notification. The same `id` replaces an earlier one.
struct ReminderNotification: Equatable, Sendable {
    let id: String
    /// Year to minute without a time zone, so it follows the phone when the user travels.
    let components: DateComponents
    let title: String
    let body: String
}

/// The part of the system's notification centre the reminder needs, so tests can replace it.
protocol ReminderCenter: Sendable {
    func permission() async -> ReminderPermission
    /// Shows the system prompt the first time. Later calls return the earlier answer.
    func requestPermission() async -> Bool
    /// Replaces every waiting reminder of this kind with `notifications`.
    func replaceAll(_ kind: ReminderKind, with notifications: [ReminderNotification]) async
}

struct SystemReminderCenter: ReminderCenter {
    func permission() async -> ReminderPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .denied
        default: .allowed
        }
    }

    func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func replaceAll(_ kind: ReminderKind, with notifications: [ReminderNotification]) async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(kind.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        for notification in notifications {
            let content = UNMutableNotificationContent()
            content.title = notification.title
            content.body = notification.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: notification.components, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger))
            } catch {
                Logger.reminders.error("Scheduling a reminder failed: \(String(reflecting: type(of: error)), privacy: .public)")
            }
        }
    }
}

/// Tells the app when a reminder was tapped. `UNUserNotificationCenter` holds its delegate weakly,
/// so the owner has to keep this alive.
final class ReminderTapHandler: NSObject, UNUserNotificationCenterDelegate {
    private let onTap: @MainActor @Sendable (ReminderKind) -> Void

    init(onTap: @escaping @MainActor @Sendable (ReminderKind) -> Void) {
        self.onTap = onTap
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let kind = ReminderKind(notificationID: response.notification.request.identifier) {
            let onTap = onTap
            Task { @MainActor in onTap(kind) }
        }
        completionHandler()
    }
}

extension Logger {
    static let reminders = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Randnotiz", category: "reminders")
}
