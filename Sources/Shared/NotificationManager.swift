import UserNotifications
import AppKit

/// Manages push notification requests and completion sounds for pomodoro phases.
final class NotificationManager: ObservableObject {

    static let shared = NotificationManager()

    private var _center: UNUserNotificationCenter?
    private var centerReady = false
    private var currentSound: NSSound?

    private init() {
        if Thread.isMainThread {
            _center = UNUserNotificationCenter.current()
            centerReady = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.requestPermission()
            }
        } else {
            DispatchQueue.main.async { [weak self] in
                self?._center = UNUserNotificationCenter.current()
                self?.centerReady = true
            }
        }
    }

    /// Requests notification permission. Shows the system dialog.
    func requestPermission() {
        guard let center = _center else { return }
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            if granted {
                self?.setupCategories()
            }
        }
    }

    /// Plays a completion alert. Different sounds for work vs break.
    func playCompletionSound(for phase: PomodoroPhase) {
        switch phase {
        case .work:
            // Work complete: 3 confident Hero beeps
            playBeep(times: 3, interval: 0.25, preferred: "Hero")
        case .shortBreak:
            // Break complete: 2 gentle Tink beeps
            playBeep(times: 2, interval: 0.3, preferred: "Tink")
        case .longBreak:
            // Long break: 4 ascending beeps
            playBeep(times: 4, interval: 0.2, preferred: "Hero")
        }
    }

    private func playBeep(times: Int, interval: TimeInterval, preferred: String = "Hero") {
        guard times > 0 else { return }

        // Try preferred sound first, then fallbacks
        let preferredPath = "/System/Library/Sounds/\(preferred).aiff"
        var paths = [preferredPath]
        paths.append(contentsOf: [
            "/System/Library/Sounds/Hero.aiff",
            "/System/Library/Sounds/Tink.aiff",
            "/System/Library/Sounds/Ping.aiff",
            "/System/Library/Sounds/Glass.aiff",
            "/System/Library/Sounds/Pop.aiff",
        ])

        for path in paths {
            if FileManager.default.fileExists(atPath: path),
               let sound = NSSound(contentsOfFile: path, byReference: false) {
                currentSound = sound
                sound.play()
                if times > 1 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
                        self?.playBeep(times: times - 1, interval: interval)
                    }
                }
                return
            }
        }
    }

    /// Schedules a system notification for a phase that just completed.
    func scheduleCompletionNotification(for completedPhase: PomodoroPhase) {
        guard let center = _center, centerReady else { return }

        let content = UNMutableNotificationContent()
        let s = PomodoroSettings.shared
        let now = Date()
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        let nowStr = fmt.string(from: now)

        switch completedPhase {
        case .work:
            let endStr = fmt.string(from: now.addingTimeInterval(s.shortBreakDuration))
            content.title = "🍅 专注完成"
            content.subtitle = "休息 \(s.shortBreakMinutes) 分钟 · 直到 \(endStr)"
        case .shortBreak:
            let endStr = fmt.string(from: now.addingTimeInterval(s.workDuration))
            content.title = "☕ 休息结束"
            content.subtitle = "专注 \(s.workMinutes) 分钟 · 直到 \(endStr)"
        case .longBreak:
            let endStr = fmt.string(from: now.addingTimeInterval(s.workDuration))
            content.title = "🌊 长休息结束"
            content.subtitle = "专注 \(s.workMinutes) 分钟 · 直到 \(endStr)"
        }
        content.body = "当前时间 \(nowStr)"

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
