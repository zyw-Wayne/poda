import Foundation

/// Describes the three states of a pomodoro session.
public enum PomodoroSessionState {

    /// No session is active.
    case inactive

    /// A work session is in progress.
    case working

    /// A break session is in progress.
    case breaking

    /// Whether the session is currently idle.
    public var isInactive: Bool {
        self == .inactive
    }

    /// Whether the session is currently in progress.
    public var isActive: Bool {
        !isInactive
    }
}

/// Errors that can occur during pomodoro session management.
public enum PomodoroError: Error, CustomStringConvertible {

    /// Attempted to start a session while one is already running.
    case alreadyRunning

    /// Attempted to stop a session that is not running.
    case notRunning

    /// Attempted an invalid state transition.
    case invalidTransition(from: PomodoroSessionState, to: PomodoroSessionState)

    /// The description for debugging.
    public var description: String {
        switch self {
        case .alreadyRunning:
            return "Cannot start: a pomodoro session is already running."
        case .notRunning:
            return "Cannot stop: no pomodoro session is running."
        case .invalidTransition(let from, let to):
            return "Invalid state transition from \(from) to \(to)."
        }
    }
}

/// A pomodoro engine that manages work/break cycles with precise timing.
public final class PomodoroEngine: ObservableObject {

    // MARK: - Published Properties

    /// The current session state.
    @Published public var sessionState: PomodoroSessionState = .inactive

    /// Remaining time in the current session, in seconds.
    @Published public var remainingTime: TimeInterval = AppConstants.defaultWorkDuration

    /// The number of completed pomodoro sessions so far.
    @Published public var completedSessions: Int = 0

    // MARK: - Private State

    /// The underlying timer that drives countdown updates.
    private var countdownTimer: Timer?

    /// The total duration of the current session.
    private var currentSessionDuration: TimeInterval = AppConstants.defaultWorkDuration

    /// Whether the current session is a work session or a break.
    private var isWorkPhase: Bool = true

    /// The number of consecutive work sessions completed.
    private var sessionCount: Int = 0

    // MARK: - Initialization

    /// Initializes a new pomodoro engine with default durations.
    public init() {
        self.currentSessionDuration = AppConstants.defaultWorkDuration
    }

    // MARK: - Session Lifecycle

    /// Starts a new pomodoro session.
    /// - Returns: Void on success; throws ``PomodoroError.alreadyRunning`` if a session is already active.
    /// - Throws: ``PomodoroError`` when the session cannot be started.
    public func startSession() throws {
        guard sessionState.isInactive else {
            throw PomodoroError.alreadyRunning
        }

        isWorkPhase = true
        currentSessionDuration = AppConstants.defaultWorkDuration
        startCurrentPhase()
    }

    /// Stops the current pomodoro session and resets state.
    /// - Returns: Void on success; throws ``PomodoroError.notRunning`` if no session is active.
    /// - Throws: ``PomodoroError`` when the session cannot be stopped.
    public func stopSession() throws {
        guard !sessionState.isInactive else {
            throw PomodoroError.notRunning
        }

        invalidateTimer()
        sessionState = .inactive
        remainingTime = currentSessionDuration
    }

    /// Pauses the current session, preserving elapsed progress.
    /// - Returns: Void on success; throws ``PomodoroError.notRunning`` if no session is active.
    /// - Throws: ``PomodoroError`` when the session cannot be paused.
    public func pauseSession() throws {
        guard !sessionState.isInactive else {
            throw PomodoroError.notRunning
        }
        invalidateTimer()
    }

    /// Resumes a previously paused session.
    /// - Returns: Void on success; throws ``PomodoroError.notRunning`` when session is inactive.
    /// - Throws: ``PomodoroError`` when the session cannot be resumed.
    public func resumeSession() throws {
        guard !sessionState.isInactive else {
            throw PomodoroError.notRunning
        }
        startCurrentPhase()
    }

    // MARK: - Internal

    /// Advances the session to the next phase (swap work/break).
    func advanceToNextPhase() {
        sessionCount += 1
        completedSessions = sessionCount

        if isWorkPhase {
            // Finished a work session: decide whether to give a short or long break.
            if sessionCount % AppConstants.sessionsBeforeLongBreak == 0 {
                isWorkPhase = false
                currentSessionDuration = AppConstants.defaultLongBreakDuration
                sessionState = .breaking
            } else {
                isWorkPhase = false
                currentSessionDuration = AppConstants.defaultShortBreakDuration
                sessionState = .breaking
            }
        } else {
            // Finished a break: go back to work.
            isWorkPhase = true
            currentSessionDuration = AppConstants.defaultWorkDuration
            sessionState = .working
        }

        remainingTime = currentSessionDuration
        startCurrentPhase()
    }

    /// Resets all session counters and returns to the initial state.
    public func reset() {
        invalidateTimer()
        sessionState = .inactive
        remainingTime = AppConstants.defaultWorkDuration
        completedSessions = 0
        sessionCount = 0
        isWorkPhase = true
        currentSessionDuration = AppConstants.defaultWorkDuration
    }

    // MARK: - Timer Management

    /// Begins (or resumes) the countdown timer for the current phase.
    private func startCurrentPhase() {
        invalidateTimer()
        sessionState = isWorkPhase ? .working : .breaking

        countdownTimer = Timer.scheduledTimer(
            withTimeInterval: 1,
            repeats: true
        ) { [weak self] _ in
            guard let self = self else { return }
            self.tick()
        }
    }

    /// Performs a single countdown tick.
    private func tick() {
        guard remainingTime > 0 else {
            invalidateTimer()
            NotificationCenter.default.post(name: sessionEndNotification, object: nil)
            advanceToNextPhase()
            return
        }

        remainingTime -= 1
    }

    /// Invalidates the countdown timer and clears the reference.
    private func invalidateTimer() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }
}

// MARK: - Notifications

extension PomodoroEngine {

    /// Posted when a session ends (either naturally or via stop).
    public static let sessionEndNotification = Notification.Name("com.zyw-wayne.poda.PomodoroEngine.sessionEnded")

    /// Posted when the timer reaches zero for the current phase.
    public static let phaseCompletedNotification = Notification.Name("com.zyw-wayne.poda.PomodoroEngine.phaseCompleted")
}
