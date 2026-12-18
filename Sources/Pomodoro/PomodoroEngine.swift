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
/// delayed (sleep, throttling, …). The timer only drives UI refresh, and the
/// published value is quantised to whole seconds so it changes once per second
/// instead of at the polling rate.
final class PomodoroEngine: ObservableObject {
    static let shared = PomodoroEngine()

    /// Countdown polling interval. Kept below one second so timer jitter never
    /// makes the displayed second stall; only whole-second changes are published.
    private static let tickInterval: TimeInterval = 0.5

    @Published private(set) var state: PomodoroState = .idle
    @Published var currentPhase: PomodoroPhase = .work
    /// Remaining seconds, quantised to whole seconds.
    @Published var remainingTime: TimeInterval = PomodoroSettings.shared.workDuration
    /// Duration snapshotted when the phase started. Editing the settings while a
    /// phase runs must not rescale the progress ring or inflate the credited time.
    @Published private(set) var phaseDuration: TimeInterval = PomodoroSettings.shared.workDuration
    /// Work phases completed over the whole session (statistics, notifications).
    @Published private(set) var cycleCount: Int = 0
    /// Work phases completed inside the current long-break cycle (the dials).
    @Published private(set) var completedInCycle: Int = 0
    @Published private(set) var totalFocusTime: TimeInterval = 0
    @Published private(set) var totalBreakTime: TimeInterval = 0

    /// Uptime (seconds) at which the current phase ends. Basis of the countdown.
    private var phaseDeadline: TimeInterval = 0
    private var timer: Timer?

    /// Monotonic clock. Injectable so tests can advance time deterministically.
    var now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }

    /// When false, `startTimer()` records the deadline but installs no `Timer`.
    /// Tests drive `tick()` directly instead.
    var isTimerEnabled = true

    /// Work phases per long-break cycle, clamped against out-of-range stored values.
    var cyclesPerLongBreak: Int { PomodoroSettings.shared.safeCyclesBeforeLongBreak }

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
        if state == .idle {
            // A fresh start always uses the current settings; a paused phase
            // keeps its snapshot and resumes through `resume()`.
            phaseDuration = currentPhase.duration
            remainingTime = phaseDuration
        }
        state = .running
        startTimer()
    }

    /// Pauses the timer and suspends audio (saved so `resume()` can restore it).
    func pause() {
        state = .paused
        cancelTimer()
        suspendAudio()
    }

    func resume() {
        state = .running
        startTimer()
        restoreAudio()
    }

    /// Ends the current phase early without crediting it: no cycle counter, no
    /// cumulative time, no completion sound or notification. Only a phase that
    /// actually ran down to zero counts as completed.
    func skip() {
        cancelTimer()
        advanceToNextPhase(completed: false)
    }

    func reset() {
        cancelTimer()
        state = .idle
        currentPhase = .work
        phaseDuration = PomodoroSettings.shared.workDuration
        remainingTime = phaseDuration
        cycleCount = 0
        completedInCycle = 0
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
        cancelTimer()
        phaseDeadline = now() + remainingTime
        guard isTimerEnabled else { return }
        let timer = Timer(timeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = 0.1
        // `.default` mode does not fire while a modal panel (NSOpenPanel) or a
        // menu tracking loop runs, which froze the countdown whenever the user
        // opened the music folder picker.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func cancelTimer() {
        timer?.invalidate()
        timer = nil
    }

    /// Advances the countdown. Internal so tests can drive it with an injected clock.
    func tick() {
        guard state == .running else { return }
        let remaining = phaseDeadline - now()
        guard remaining > 0 else {
            remainingTime = 0
            advanceToNextPhase(completed: true)
            return
        }
        let wholeSeconds = TimeInterval(Int(remaining.rounded(.up)))
        guard wholeSeconds != remainingTime else { return }
        remainingTime = wholeSeconds
    }

    private func advanceToNextPhase(completed: Bool) {
        cancelTimer()

        let finishedPhase = currentPhase
        if completed {
            switch finishedPhase {
            case .work: totalFocusTime += phaseDuration
            case .shortBreak, .longBreak: totalBreakTime += phaseDuration
            }
        }

        switch finishedPhase {
        case .work:
            if completed {
                cycleCount += 1
                completedInCycle += 1
            }
            // An uncompleted work phase never earns a long break.
            currentPhase = (completed && completedInCycle % cyclesPerLongBreak == 0)
                ? .longBreak : .shortBreak
        case .shortBreak:
            currentPhase = .work
        case .longBreak:
            currentPhase = .work
        }

        // The notification reports the cycle that just finished; the dials reset
        // only once the long break is over.
        let reportedCycles = completedInCycle
        if finishedPhase == .longBreak { completedInCycle = 0 }

        phaseDuration = currentPhase.duration
        remainingTime = phaseDuration
        state = .running

        // Auto-stop/restore audio on phase transitions (works even when popup is closed)
        handleAudioForPhaseChange(newPhase: currentPhase)

        if isSideEffectsEnabled && completed {
            NotificationManager.shared.playCompletionSound(for: finishedPhase)
            NotificationManager.shared.scheduleCompletionNotification(
                for: finishedPhase,
                nextPhase: currentPhase,
                cycleCount: reportedCycles,
                totalCycles: cyclesPerLongBreak,
                totalFocus: totalFocusTime,
                totalBreak: totalBreakTime
            )
        }
        startTimer()
    }
}
