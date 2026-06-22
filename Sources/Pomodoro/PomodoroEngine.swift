import Foundation

/// Represents the current phase of a pomodoro cycle.
enum PomodoroPhase: String {
    /// Active work period.
    case work
    /// Short break between work periods.
    case shortBreak
    /// Long break after completing the configured number of cycles.
    case longBreak

    /// Duration for this phase in seconds.
    var duration: TimeInterval {
        switch self {
        case .work:
            return AppConstants.Pomodoro.workDuration
        case .shortBreak:
            return AppConstants.Pomodoro.shortBreakDuration
        case .longBreak:
            return AppConstants.Pomodoro.longBreakDuration
        }
    }
}

/// Current state of the pomodoro engine.
enum PomodoroState: Equatable {
    /// Not running, no active session.
    case idle
    /// Timer is actively counting down.
    case running
    /// Timer is paused, remaining time preserved.
    case paused
}

/// Core pomodoro timer engine. Drives phase transitions and notifies observers.
final class PomodoroEngine: ObservableObject {

    // MARK: - Published State

    /// Current engine state (idle, running, paused).
    @Published private(set) var state: PomodoroState = .idle

    /// Current phase (work, short break, long break).
    @Published var currentPhase: PomodoroPhase = .work

    /// Remaining time in the current phase, in seconds.
    @Published var remainingTime: TimeInterval = AppConstants.Pomodoro.workDuration

    /// Number of work cycles completed in the current session.
    @Published var cycleCount: Int = 0

    // MARK: - Private State

    /// The underlying timer driving countdown.
    private var timer: Timer?

    /// Whether a session is active (started but not yet ended).
    private var isActive = false

    // MARK: - Public API

    /// Starts or resumes the pomodoro timer.
    func start() {
        if !isActive {
            reset()
        }
        isActive = true
        state = .running
        startTimer()
    }

    /// Pauses the timer, preserving remaining time.
    func pause() {
        state = .paused
        timer?.invalidate()
        timer = nil
    }

    /// Resumes from paused state.
    func resume() {
        state = .running
        startTimer()
    }

    /// Skips the current phase and advances to the next.
    func skip() {
        timer?.invalidate()
        timer = nil
        advanceToNextPhase()
    }

    /// Completes the current phase (used internally and in tests).
    func completePhase() {
        timer?.invalidate()
        timer = nil
        advanceToNextPhase()
    }

    /// Resets the engine to initial idle state.
    func reset() {
        timer?.invalidate()
        timer = nil
        state = .idle
        currentPhase = .work
        remainingTime = AppConstants.Pomodoro.workDuration
        cycleCount = 0
        isActive = false
    }

    // MARK: - Internal

    /// Returns the elapsed time in the current phase.
    var elapsedTime: TimeInterval {
        currentPhase.duration - remainingTime
    }

    // MARK: - Private

    /// Starts the countdown timer.
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.tick()
        }
    }

    /// Decrements remaining time by 1 second. Completes phase when time reaches 0.
    private func tick() {
        guard remainingTime > 0 else { return }
        remainingTime -= 1

        if remainingTime <= 0 {
            advanceToNextPhase()
        }
    }

    /// Advances to the next phase in the cycle.
    private func advanceToNextPhase() {
        switch currentPhase {
        case .work:
            cycleCount += 1
            if cycleCount % AppConstants.Pomodoro.cyclesBeforeLongBreak == 0 {
                currentPhase = .longBreak
            } else {
                currentPhase = .shortBreak
            }
        case .shortBreak, .longBreak:
            currentPhase = .work
        }
        remainingTime = currentPhase.duration
        // Notify manager of phase completion
        NotificationManager.shared.scheduleCompletionNotification(for: currentPhase)
        // Auto-start the new phase countdown
        startTimer()
    }
}
