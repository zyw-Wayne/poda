import SwiftUI

/// Displays the core pomodoro UI: timer circle, phase label, and control buttons.
public struct PomodoroView: View {

    /// The shared pomodoro engine driving this view.
    private let engine: PomodoroEngine

    /// Initializes a new pomodoro view.
    /// - Parameter engine: The ``PomodoroEngine`` instance to observe.
    public init(engine: PomodoroEngine = PomodoroEngine()) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 16) {
            phaseLabel
            timerDisplay
            controlButtons
        }
        .padding()
        .onReceive(engine.$sessionState) { _ in }
        .onReceive(engine.$remainingTime) { _ in }
        .onReceive(engine.$completedSessions) { _ in }
    }

    // MARK: - Subviews

    /// A label indicating whether the current phase is Work or Break.
    private var phaseLabel: some View {
        Text(phaseText)
            .font(.headline)
            .foregroundStyle(phaseColor)
    }

    /// A monospaced numeric display of the remaining time.
    private var timerDisplay: some View {
        Text(formatTime(engine.remainingTime))
            .font(.system(size: 64, design: .monospaced, weight: .thin))
    }

    /// Row of control buttons: start, pause/resume, stop, reset.
    private var controlButtons: some View {
        HStack(spacing: 12) {
            startButton
            pauseButton
            stopButton
            resetButton
        }
    }

    private var startButton: some Button {
            Button(action: handleStart, label: {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
            })
            .buttonStyle(.plain)
            .help(LocalizationManager.shared.localize(key: "button.start"))
        }

    private var pauseButton: some Button {
            Button(action: handlePause, label: {
                Image(systemName: "pause.circle.fill")
                    .font(.title2)
            })
            .buttonStyle(.plain)
            .help(LocalizationManager.shared.localize(key: "button.pause"))
        }

    private var stopButton: some Button {
            Button(action: handleStop, label: {
                Image(systemName: "stop.circle.fill")
                    .font(.title2)
            })
            .buttonStyle(.plain)
            .help(LocalizationManager.shared.localize(key: "button.stop"))
        }

    private var resetButton: some Button {
            Button(action: handleReset, label: {
                Image(systemName: "arrow.counterclockwise.circle.fill")
                    .font(.title2)
            })
            .buttonStyle(.plain)
            .help(LocalizationManager.shared.localize(key: "button.reset"))
        }

    // MARK: - Computed Properties

    private var phaseText: String {
        switch engine.sessionState {
        case .working:
            return LocalizationManager.shared.localize(key: "phase.working")
        case .breaking:
            return LocalizationManager.shared.localize(key: "phase.breaking")
        case .inactive:
            return LocalizationManager.shared.localize(key: "phase.inactive")
        }
    }

    private var phaseColor: Color {
        switch engine.sessionState {
        case .working:
            return .accentColor
        case .breaking:
            return .green
        case .inactive:
            return .secondary
        }
    }

    // MARK: - Formatting

    /// Formats a time interval as HH:MM:SS.
    /// - Parameter time: The time interval to format.
    /// - Returns: A human-readable string like "00:25:00".
    private func formatTime(_ time: TimeInterval) -> String {
        let hours = Int(time) / 3600
        let minutes = (Int(time) % 3600) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    // MARK: - Action Handlers

    private func handleStart() {
        try? engine.startSession()
    }

    private func handlePause() {
        if engine.sessionState.isActive {
            try? engine.pauseSession()
        }
    }

    private func handleStop() {
        try? engine.stopSession()
    }

    private func handleReset() {
        engine.reset()
    }
}

// MARK: - Preview

#if DEBUG
struct PomodoroView_Previews: PreviewProvider {
    static var previews: some View {
        PomodoroView()
            .previewDisplayName("Pomodoro View")
    }
}
#endif
