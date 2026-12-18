import UserNotifications
import AppKit

/// Manages push notification requests and completion sounds for pomodoro phases.
final class NotificationManager: NSObject, ObservableObject, NSSoundDelegate {

    static let shared = NotificationManager()

    private var _center: UNUserNotificationCenter?
    private var centerReady = false
    private var hasRequestedPermission = false
    /// Sounds stay referenced until they finish. Keeping only the latest one let
    /// the earlier beeps of a burst be deallocated mid-playback, cutting the
    /// completion sound short.
    private var activeSounds: [NSSound] = []

    /// Reusable date formatter for notification timestamps.
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private override init() {
        super.init()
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

    /// Idempotent: the panel's `onAppear` fires on every open, and re-requesting
    /// authorisation each time has no effect beyond extra IPC.
    func requestPermission() {
        guard !hasRequestedPermission, let center = _center else { return }
        hasRequestedPermission = true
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
        guard times > 0, let path = Self.availableSoundPath(preferred: preferred) else { return }
        playBeep(times: times, interval: interval, path: path)
    }

    private func playBeep(times: Int, interval: TimeInterval, path: String) {
        guard times > 0, let sound = NSSound(contentsOfFile: path, byReference: false) else { return }
        activeSounds.append(sound)
        sound.delegate = self
        sound.play()
        guard times > 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
            self?.playBeep(times: times - 1, interval: interval, path: path)
        }
    }

    /// First sound file that exists on this system, so a missing preferred sound
    /// still produces an audible completion cue.
    private static func availableSoundPath(preferred: String) -> String? {
        var paths = ["/System/Library/Sounds/\(preferred).aiff"]
        paths.append(contentsOf: [
            "/System/Library/Sounds/Hero.aiff", "/System/Library/Sounds/Tink.aiff",
            "/System/Library/Sounds/Ping.aiff", "/System/Library/Sounds/Glass.aiff",
            "/System/Library/Sounds/Pop.aiff",
        ])
        return paths.first { FileManager.default.fileExists(atPath: $0) }
    }

    func sound(_ sound: NSSound, didFinishPlaying finished: Bool) {
        activeSounds.removeAll { $0 === sound }
    }

    // MARK: - Notification

    /// Notification copy, separated from delivery so it can be asserted without
    /// a notification centre.
    struct CompletionContent: Equatable {
        let title: String
        let subtitle: String
        let body: String
    }

    /// Builds the copy for the phase that just finished. The subtitle always
    /// describes the *next* phase, so a long break is never announced as a
    /// short one.
    static func completionContent(for completedPhase: PomodoroPhase,
                                  nextPhase: PomodoroPhase,
                                  cycleCount: Int,
                                  totalCycles: Int,
                                  totalFocus: TimeInterval,
                                  totalBreak: TimeInterval,
                                  now: Date,
                                  formatter: DateFormatter = timeFormatter) -> CompletionContent {
        let stamp = formatter.string(from: now)
        let end = formatter.string(from: now.addingTimeInterval(nextPhase.duration))
        let nextMinutes = Int(nextPhase.duration) / 60
        let minutes: (TimeInterval) -> String = { "\(Int($0) / 60)分钟" }

        switch completedPhase {
        case .work:
            return CompletionContent(
                title: "🍅 专注完成",
                subtitle: "休息 \(nextMinutes) 分钟 · 直到 \(end)",
                body: "第 \(cycleCount)/\(totalCycles) 轮 · 累计专注 \(minutes(totalFocus)) · \(stamp)")
        case .shortBreak:
            return CompletionContent(
                title: "☕ 休息结束",
                subtitle: "专注 \(nextMinutes) 分钟 · 直到 \(end)",
                body: "第 \(cycleCount + 1)/\(totalCycles) 轮 · 累计休息 \(minutes(totalBreak)) · \(stamp)")
        case .longBreak:
            return CompletionContent(
                title: "🌊 长休息结束",
                subtitle: "专注 \(nextMinutes) 分钟 · 直到 \(end)",
                body: "已完成 \(cycleCount) 轮 · 累计专注 \(minutes(totalFocus)) · \(stamp)")
        }
    }

    func scheduleCompletionNotification(for completedPhase: PomodoroPhase,
                                         nextPhase: PomodoroPhase,
                                         cycleCount: Int = 0, totalCycles: Int = 4,
                                         totalFocus: TimeInterval = 0, totalBreak: TimeInterval = 0) {
        guard let center = _center, centerReady else { return }

        let copy = Self.completionContent(
            for: completedPhase,
            nextPhase: nextPhase,
            cycleCount: cycleCount,
            totalCycles: totalCycles,
            totalFocus: totalFocus,
            totalBreak: totalBreak,
            now: Date()
        )

        let content = UNMutableNotificationContent()
        content.title = copy.title
        content.subtitle = copy.subtitle
        content.body = copy.body
        content.sound = .default
        content.categoryIdentifier = "PHASE_COMPLETE"
        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.5, repeats: false))
        center.add(request)
    }
}
