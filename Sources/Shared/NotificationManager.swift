import UserNotifications
import AppKit

/// Manages push notification requests and completion sounds for pomodoro phases.
final class NotificationManager: ObservableObject {

    static let shared = NotificationManager()

    private var _center: UNUserNotificationCenter?
    private var centerReady = false
    private var currentSound: NSSound?

    private init() {
        // Initialize UNUserNotificationCenter. On macOS 15 MenuBarExtra apps
        // this can sometimes be unavailable at launch; retry a few times.
        initCenterWithRetry()
    }

    private func initCenterWithRetry(retries: Int = 3) {
        guard retries > 0 else { return }
        if Thread.isMainThread {
            _center = UNUserNotificationCenter.current()
            centerReady = true
            // Even if centerReady is true, permission dialog might not appear
            // automatically. Call requestPermission after a short delay.
            if _center != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    self?.requestPermission()
                }
            }
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.initCenterWithRetry(retries: retries)
            }
        }
    }

    /// Requests notification permission. Shows the system dialog.
    func requestPermission() {
        guard let center = _center else {
            // If center is not available, try again after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.requestPermission()
            }
            return
        }
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            if granted {
                self?.setupCategories()
            }
        }
    }

    /// Plays a prominent completion alert: 3 rapid beeps.
    func playCompletionSound() {
        // Play the sound 3 times with a short gap for audibility
        playBeep(times: 3, interval: 0.25)
    }

    private func playBeep(times: Int, interval: TimeInterval) {
        guard times > 0 else { return }

        let paths = [
            "/System/Library/Sounds/Hero.aiff",
            "/System/Library/Sounds/Tink.aiff",
            "/System/Library/Sounds/Ping.aiff",
            "/System/Library/Sounds/Glass.aiff",
            "/System/Library/Sounds/Pop.aiff",
        ]

        for path in paths {
            if FileManager.default.fileExists(atPath: path),
               let sound = NSSound(contentsOfFile: path, byReference: false) {
                currentSound = sound
                sound.play()

                // Schedule the next beep
                if times > 1 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
                        self?.playBeep(times: times - 1, interval: interval)
                    }
                }
                return
            }
        }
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

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.5, repeats: false)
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
