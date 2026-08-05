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
///
/// Remaining time is derived from a monotonic clock (`systemUptime`) rather than
/// a per-second decrement, so the countdown does not drift when the run loop is
/// delayed (sleep, throttling, …). The timer only drives UI refresh.
final class PomodoroEngine: ObservableObject {
    static let shared = PomodoroEngine()

    @Published private(set) var state: PomodoroState = .idle
    @Published var currentPhase: PomodoroPhase = .work
    @Published var remainingTime: TimeInterval = PomodoroSettings.shared.workDuration
    @Published var cycleCount: Int = 0
    @Published private(set) var totalFocusTime: TimeInterval = 0
    @Published private(set) var totalBreakTime: TimeInterval = 0

    /// Uptime (seconds) at which the current phase ends. Basis of the countdown.
    private var phaseEndUptime: TimeInterval = 0
    private var timer: Timer?

    /// When false, phase-completion side effects (completion sound, notification)
    /// are skipped. Tests disable this to avoid `UNUserNotificationCenter` in a
    /// bundle-less test process, where it raises NSInternalInconsistencyException.
    var isSideEffectsEnabled = true

    // Saved audio state for auto-pause/restore. Lives here (not in PomodoroView)
    // so it works even when the popup is closed. Written on pause and on entering
    // a break (when stopAudioOnBreak is on); consumed on resume and on entering work.
    private var savedNoiseType: NoiseType?
    private var savedNoiseVolume: Double = 0.5
    private var savedMusicWasPlaying = false

    // MARK: - Public API

    func start() {
        if state == .idle && remainingTime <= 0 {
            remainingTime = currentPhase.duration
        }
        state = .running
        startTimer()
    }

    /// Pauses the timer and suspends audio (saved so `resume()` can restore it).
    func pause() {
        state = .paused
        timer?.invalidate()
        timer = nil
        suspendAudio()
    }

    func resume() {
        state = .running
        startTimer()
        restoreAudio()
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
        NoiseGenerator.shared.stop()
        MusicPlayer.shared.stop()
        savedNoiseType = nil
        savedMusicWasPlaying = false
    }

    /// Clears any pending audio auto-restore. The UI calls this whenever the
    /// user manually plays or stops audio, so a manual action is never overridden
    /// by an older auto-restore on the next resume or phase transition.
    func clearAudioRestoreState() {
        savedNoiseType = nil
        savedMusicWasPlaying = false
    }

    // MARK: - Audio (single source of truth)

    /// Saves the current audio state and stops playback. Called on pause and on
    /// entering a break (when `stopAudioOnBreak` is enabled).
    private func suspendAudio() {
        let ng = NoiseGenerator.shared
        if ng.isPlaying {
            savedNoiseType = ng.currentType
            savedNoiseVolume = ng.currentVolume
            ng.stop()
        }
        let mp = MusicPlayer.shared
        if mp.isPlaying {
            savedMusicWasPlaying = true
            mp.stop()
        }
    }

    /// Restores audio saved by `suspendAudio()`, if any.
    private func restoreAudio() {
        if let noiseType = savedNoiseType {
            NoiseGenerator.shared.play(type: noiseType, volume: savedNoiseVolume)
            savedNoiseType = nil
        }
        if savedMusicWasPlaying {
            MusicPlayer.shared.play()
            savedMusicWasPlaying = false
        }
    }

    /// Stops audio when entering a break (if setting enabled), restores when entering work.
    /// Lives in the engine so it works even when the menu bar popup is closed.
    private func handleAudioForPhaseChange(newPhase: PomodoroPhase) {
        if newPhase == .work {
            restoreAudio()
        } else if PomodoroSettings.shared.stopAudioOnBreak {
            suspendAudio()
        }
    }

    // MARK: - Timer

    private func startTimer() {
        phaseEndUptime = ProcessInfo.processInfo.systemUptime + remainingTime
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let newRemaining = phaseEndUptime - now
        if newRemaining <= 0 {
            remainingTime = 0
            advanceToNextPhase()
        } else {
            remainingTime = newRemaining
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

        // Auto-stop/restore audio on phase transitions (works even when popup is closed)
        handleAudioForPhaseChange(newPhase: currentPhase)

        if isSideEffectsEnabled {
            NotificationManager.shared.playCompletionSound(for: completedPhase)
            NotificationManager.shared.scheduleCompletionNotification(
                for: completedPhase,
                cycleCount: cycleCount,
                totalCycles: PomodoroSettings.shared.cyclesBeforeLongBreak,
                totalFocus: totalFocusTime,
                totalBreak: totalBreakTime
            )
        }
        startTimer()
    }
}
