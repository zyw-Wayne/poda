import UserNotifications

/// Manages push notification requests for pomodoro phase completions.
final class NotificationManager: ObservableObject {

    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()

    private init() {}

    /// Requests notification permission and registers categories.
    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound]) { granted, error in
            if let error {
                // Notification permission denied — timer still works silently
                return
            }
            if granted {
                setupCategories()
            }
        }
    }

    /// Schedules a notification for pomodoro phase completion.
    func scheduleCompletionNotification(for phase: PomodoroPhase) {
        let content = UNMutableNotificationContent()

        switch phase {
        case .work:
            content.title = String(localized: "notification.workComplete")
            content.body = String(localized: "notification.workCompleteBody")
        case .shortBreak:
            content.title = String(localized: "notification.breakComplete")
            content.body = String(localized: "notification.breakCompleteBody")
        case .longBreak:
            content.title = String(localized: "notification.longBreakComplete")
            content.body = String(localized: "notification.longBreakCompleteBody")
        }

        content.sound = .default
        content.categoryIdentifier = "PHASE_COMPLETE"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request)
    }

    private func setupCategories() {
        let category = UNNotificationCategory(
            identifier: "PHASE_COMPLETE",
            actions: [],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }
}
