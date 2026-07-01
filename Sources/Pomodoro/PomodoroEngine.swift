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
    static let shared = PomodoroEngine()

    @Published private(set) var state: PomodoroState = .idle
    @Published var currentPhase: PomodoroPhase = .work
    @Published var remainingTime: TimeInterval = PomodoroSettings.shared.workDuration
    @Published var cycleCount: Int = 0
    @Published private(set) var totalFocusTime: TimeInterval = 0
    @Published private(set) var totalBreakTime: TimeInterval = 0

    private var timer: Timer?

    // MARK: - Public API

    func start() {
        if state == .idle && remainingTime <= 0 {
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

    func reset() {
        timer?.invalidate()
        timer = nil
        state = .idle
        currentPhase = .work
        remainingTime = PomodoroSettings.shared.workDuration
        cycleCount = 0
        totalFocusTime = 0
        totalBreakTime = 0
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
        timer?.invalidate()
        timer = nil

        // Track cumulative time for the phase that just finished
        switch currentPhase {
        case .work:      totalFocusTime += currentPhase.duration
        case .shortBreak, .longBreak: totalBreakTime += currentPhase.duration
        }

        let completedPhase = currentPhase

        switch currentPhase {
        case .work:
            cycleCount += 1
            currentPhase = (cycleCount % PomodoroSettings.shared.cyclesBeforeLongBreak == 0)
                ? .longBreak : .shortBreak
        case .shortBreak, .longBreak:
            currentPhase = .work
        }
        remainingTime = currentPhase.duration
        state = .running
        NotificationManager.shared.playCompletionSound(for: completedPhase)
        NotificationManager.shared.scheduleCompletionNotification(
            for: completedPhase,
            cycleCount: cycleCount,
            totalCycles: PomodoroSettings.shared.cyclesBeforeLongBreak,
            totalFocus: totalFocusTime,
            totalBreak: totalBreakTime
        )
        startTimer()
    }
}
