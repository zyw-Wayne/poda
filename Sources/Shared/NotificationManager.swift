import UserNotifications
import AppKit

/// Manages push notification requests and completion sounds for pomodoro phases.
/// Uses NSSound as the reliable primary alert, UNUserNotification as a bonus.
final class NotificationManager: ObservableObject {

    static let shared = NotificationManager()

    private var _center: UNUserNotificationCenter?
    private var centerReady = false

    private init() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self._center = UNUserNotificationCenter.current()
            self.centerReady = true
        }
    }

    /// Requests notification permission and registers categories.
    func requestPermission() {
        guard let center = _center else { return }
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            if granted {
                self?.setupCategories()
            }
        }
    }

    /// Plays a completion sound. Tries several built-in system sounds.
    func playCompletionSound() {
        let sound: NSSound? = NSSound(named: "Tink")
            ?? NSSound(named: "Glass")
            ?? NSSound(named: "Ping")
            ?? NSSound(named: "Pop")
            ?? NSSound(named: "Hero")
        sound?.play()
    }

    /// Schedules a system notification for pomodoro phase completion.
    func scheduleCompletionNotification(for phase: PomodoroPhase) {
        guard let center = _center, centerReady else { return }

        let content = UNMutableNotificationContent()

        switch phase {
        case .work:
            content.title = "专注完成"
            content.body = "休息 5 分钟"
        case .shortBreak:
            content.title = "休息结束"
            content.body = "准备好下一个番茄了吗？"
        case .longBreak:
            content.title = "做得好！"
            content.body = "已完成 4 个番茄"
        }

        content.sound = .default
        content.categoryIdentifier = "PHASE_COMPLETE"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        center.add(request)
    }

    private func setupCategories() {
        guard let center = _center else { return }
        let category = UNNotificationCategory(
            identifier: "PHASE_COMPLETE",
            actions: [],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }
}
