import UserNotifications
import AppKit

/// Manages push notification requests and completion sounds for pomodoro phases.
final class NotificationManager: ObservableObject {

    static let shared = NotificationManager()

    private var _center: UNUserNotificationCenter?
    private var centerReady = false
    private var currentSound: NSSound?

    /// Reusable date formatter for notification timestamps.
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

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

    func requestPermission() {
        guard let center = _center else { return }
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    // MARK: - Completion Sound

    func playCompletionSound(for phase: PomodoroPhase) {
        switch phase {
        case .work:      playBeep(times: 3, interval: 0.25, preferred: "Hero")
        case .shortBreak: playBeep(times: 2, interval: 0.3, preferred: "Tink")
        case .longBreak:  playBeep(times: 4, interval: 0.2, preferred: "Hero")
        }
    }

    private func playBeep(times: Int, interval: TimeInterval, preferred: String = "Hero") {
        guard times > 0 else { return }
        var paths = ["/System/Library/Sounds/\(preferred).aiff"]
        paths.append(contentsOf: [
            "/System/Library/Sounds/Hero.aiff", "/System/Library/Sounds/Tink.aiff",
            "/System/Library/Sounds/Ping.aiff", "/System/Library/Sounds/Glass.aiff",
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

    // MARK: - Notification

    func scheduleCompletionNotification(for completedPhase: PomodoroPhase,
                                         cycleCount: Int = 0, totalCycles: Int = 4,
                                         totalFocus: TimeInterval = 0, totalBreak: TimeInterval = 0) {
        guard let center = _center, centerReady else { return }

        let content = UNMutableNotificationContent()
        let s = PomodoroSettings.shared
        let nowStr = Self.timeFormatter.string(from: Date())

        let fmtM: (TimeInterval) -> String = { "\(Int($0) / 60)分钟" }

        switch completedPhase {
        case .work:
            let end = Self.timeFormatter.string(from: Date().addingTimeInterval(s.shortBreakDuration))
            content.title = "🍅 专注完成"
            content.subtitle = "休息 \(s.shortBreakMinutes) 分钟 · 直到 \(end)"
            content.body = "第 \(cycleCount)/\(totalCycles) 轮 · 累计专注 \(fmtM(totalFocus)) · \(nowStr)"
        case .shortBreak:
            let end = Self.timeFormatter.string(from: Date().addingTimeInterval(s.workDuration))
            content.title = "☕ 休息结束"
            content.subtitle = "专注 \(s.workMinutes) 分钟 · 直到 \(end)"
            content.body = "第 \(cycleCount + 1)/\(totalCycles) 轮 · 累计休息 \(fmtM(totalBreak)) · \(nowStr)"
        case .longBreak:
            let end = Self.timeFormatter.string(from: Date().addingTimeInterval(s.workDuration))
            content.title = "🌊 长休息结束"
            content.subtitle = "专注 \(s.workMinutes) 分钟 · 直到 \(end)"
            content.body = "已完成 \(cycleCount) 轮 · 累计专注 \(fmtM(totalFocus)) · \(nowStr)"
        }

        content.sound = .default
        content.categoryIdentifier = "PHASE_COMPLETE"
        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.5, repeats: false))
        center.add(request)
    }
}
