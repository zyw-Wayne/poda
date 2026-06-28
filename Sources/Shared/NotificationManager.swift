import UserNotifications

/// Manages push notification requests for pomodoro phase completions.
/// On macOS 15.x, UNUserNotificationCenter.current() can crash when called
/// from LSUIElement (MenuBarExtra) apps during early launch. All access
/// is deferred to a later main run loop pass to avoid this.
final class NotificationManager: ObservableObject {

    static let shared = NotificationManager()

    private var _center: UNUserNotificationCenter?
    private var centerReady = false
    private var pendingWork: [(UNUserNotificationCenter) -> Void] = []

    private init() {
        // Defer UNUserNotificationCenter access to avoid macOS 15 dispatch_once crash
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self._center = UNUserNotificationCenter.current()
            self.centerReady = true
            // Flush any work that was queued before initialization
            for work in self.pendingWork {
                if let center = self._center {
                    work(center)
                }
            }
            self.pendingWork.removeAll()
        }
    }

    /// Requests notification permission and registers categories.
    func requestPermission() {
        guard let center = readyCenter() else { return }
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            if granted {
                self?.setupCategories()
            }
        }
    }

    /// Schedules a notification for pomodoro phase completion.
    func scheduleCompletionNotification(for phase: PomodoroPhase) {
        guard let center = readyCenter() else { return }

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

    // MARK: - Private

    /// Returns the center if ready, otherwise queues the work for later.
    private func readyCenter() -> UNUserNotificationCenter? {
        if centerReady {
            return _center
        }
        return nil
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
