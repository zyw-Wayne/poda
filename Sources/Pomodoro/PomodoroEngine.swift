import Foundation

/// Represents the current phase of a pomodoro cycle.
enum PomodoroPhase: String {
    case work
    case shortBreak
    case longBreak

    var duration: TimeInterval {
        let s = PomodoroSettings.shared
        switch self {
        case .work:      return s.workDuration
        case .shortBreak: return s.shortBreakDuration
        case .longBreak:  return s.longBreakDuration
        }
    }
}

enum PomodoroState: Equatable {
    case idle
    case running
    case paused
}

/// Core pomodoro timer engine. Drives phase transitions and notifies observers.
final class PomodoroEngine: ObservableObject {
    /// Shared instance for cross-view observation (menu bar label, etc.).
    static let shared = PomodoroEngine()

    @Published private(set) var state: PomodoroState = .idle
    @Published var currentPhase: PomodoroPhase = .work
    @Published var remainingTime: TimeInterval = PomodoroSettings.shared.workDuration
    @Published var cycleCount: Int = 0

    private var timer: Timer?

    // MARK: - Public API

    /// Starts the timer for the CURRENT phase (does NOT reset to work).
    /// Bug 3 fix: 不再调用 reset()，保留当前 phase 和 cycleCount。
    func start() {
        if state == .idle && remainingTime <= 0 {
            // Edge case: time already depleted, restart current phase
            remainingTime = currentPhase.duration
        }
        state = .running
        startTimer()
    }

    func pause() {
        state = .paused
        timer?.invalidate()
        timer = nil
    }

    func resume() {
        state = .running
        startTimer()
    }

    func skip() {
        timer?.invalidate()
        timer = nil
        advanceToNextPhase()
    }

    func completePhase() {
        timer?.invalidate()
        timer = nil
        advanceToNextPhase()
    }

    /// Resets everything back to initial state.
    func reset() {
        timer?.invalidate()
        timer = nil
        state = .idle
        currentPhase = .work
        remainingTime = PomodoroSettings.shared.workDuration
        cycleCount = 0
    }

    var elapsedTime: TimeInterval {
        currentPhase.duration - remainingTime
    }

    // MARK: - Private

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.tick()
        }
    }

    private func tick() {
        guard remainingTime > 0 else { return }
        remainingTime -= 1

        if remainingTime <= 0 {
            advanceToNextPhase()
        }
    }

    private func advanceToNextPhase() {
        // Stop the running timer
        timer?.invalidate()
        timer = nil

        // Save the phase that just completed for notification
        let completedPhase = currentPhase

        switch currentPhase {
        case .work:
            cycleCount += 1
            currentPhase = (cycleCount % PomodoroSettings.shared.cyclesBeforeLongBreak == 0)
                ? .longBreak
                : .shortBreak
        case .shortBreak, .longBreak:
            currentPhase = .work
        }
        remainingTime = currentPhase.duration
        state = .running
        NotificationManager.shared.playCompletionSound(for: completedPhase)
        NotificationManager.shared.scheduleCompletionNotification(for: completedPhase)
        startTimer()
    }
}
