import Foundation
import UserNotifications

/// Local notifications with actionable buttons, delivered even when the app is
/// backgrounded — the fix for the "notifications are unreliable" pain point.
///
/// We **schedule the notification for the deadline up front** rather than firing
/// it when the timer hits zero. That way it arrives on time even if the app is
/// suspended in the background (a JS `setTimeout` on the web can't promise this).
/// When the user returns and the timer is still running, nothing extra is needed;
/// if they pause or change things, we cancel and reschedule.
///
/// See `docs/04-notifications.md`.
@MainActor
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    /// Identifiers for the notification action buttons.
    enum Action {
        static let startBreak = "TEMPO_START_BREAK"
        static let skipBreak = "TEMPO_SKIP_BREAK"
        static let stop = "TEMPO_STOP"
        static let category = "TEMPO_TIMER"
    }

    private let pendingID = "tempo.phase.complete"

    private override init() { super.init() }

    /// Call once at launch. Registers the delegate and the action buttons.
    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let startBreak = UNNotificationAction(identifier: Action.startBreak, title: "Start Break", options: [.foreground])
        let skip = UNNotificationAction(identifier: Action.skipBreak, title: "Skip Break", options: [])
        let stop = UNNotificationAction(identifier: Action.stop, title: "Stop", options: [.destructive])
        let category = UNNotificationCategory(
            identifier: Action.category,
            actions: [startBreak, skip, stop],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    /// Ask for permission; returns whether it was granted.
    @discardableResult
    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    /// Schedule the "segment complete" notification to fire at `deadline`.
    func scheduleCompletion(at deadline: Date, title: String, body: String, withSound: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [pendingID])

        let interval = deadline.timeIntervalSinceNow
        guard interval > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = withSound ? .default : nil
        content.categoryIdentifier = Action.category
        content.interruptionLevel = .timeSensitive

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: pendingID, content: content, trigger: trigger))
    }

    /// Cancel any scheduled completion (e.g. on pause/reset).
    func cancelScheduled() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [pendingID])
    }

    /// Routes a tapped action button back to the app via `NotificationCenter`.
    /// `TimerEngine` listens for these and reacts (start break, skip, stop).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        NotificationCenter.default.post(
            name: .tempoNotificationAction,
            object: response.actionIdentifier
        )
    }

    /// Show notifications even when the app is in the foreground.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

extension Notification.Name {
    /// Posted with the tapped action identifier as `object`.
    static let tempoNotificationAction = Notification.Name("tempoNotificationAction")
}
