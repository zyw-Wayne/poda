import SwiftUI

/// Main pomodoro timer view displayed in the floating panel.
struct PomodoroView: View {
    @StateObject private var engine = PomodoroEngine()
    @StateObject private var noiseGenerator = NoiseGenerator()
    @State private var noiseType: NoiseType = .white
    @State private var noiseVolume: Double = 0.5

    var body: some View {
        VStack(spacing: 16) {
            // Phase indicator
            Text(phaseLabel)
                .font(.headline)
                .foregroundStyle(.secondary)

            // Circular progress ring
            ZStack {
                Circle()
                    .stroke(lineWidth: 8)
                    .foregroundStyle(Color.gray.opacity(0.2))

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .foregroundStyle(phaseColor)
                    .rotationEffect(.degrees(-90))

                // Time display
                Text(timeDisplay)
                    .font(.system(size: 36, weight: .medium, design: .monospaced))
            }
            .frame(width: 160, height: 160)

            // Control buttons
            HStack(spacing: 24) {
                Button(action: { engine.reset() }) {
                    Image(systemName: "xmark.circle")
                        .font(.title2)
                }
                .disabled(engine.state == .idle)

                Button(action: startAction) {
                    Image(systemName: startIcon)
                        .font(.title2)
                }

                Button(action: { engine.skip() }) {
                    Image(systemName: "forward.fill")
                        .font(.title2)
                }
            }

            // Cycle dots
            HStack(spacing: 8) {
                ForEach(0..<AppConstants.Pomodoro.cyclesBeforeLongBreak, id: \.self) { i in
                    Circle()
                        .fill(i < engine.cycleCount ? phaseColor : Color.gray.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }

            // Noise controls
            noiseControls
        }
        .padding(24)
        .onAppear {
            if engine.state == .idle && engine.cycleCount > 0 {
                // Restore state after panel reappears
            }
        }
        .onDisappear {
            noiseGenerator.stop()
        }
    }

    // MARK: - Noise Controls

    @ViewBuilder
    private var noiseControls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                ForEach(NoiseType.allCases) { type in
                    Button(action: {
                        if noiseType == type {
                            noiseGenerator.stop()
                        } else {
                            noiseType = type
                            noiseGenerator.play(type: type, volume: noiseVolume)
                        }
                    }) {
                        Image(systemName: noiseIcon(for: type))
                            .foregroundStyle(noiseType == type ? .blue : .secondary)
                    }
                }
            }

            // Volume slider
            HStack(spacing: 8) {
                Image(systemName: "speaker.wave.1")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(value: $noiseVolume, in: 0...1)
                Image(systemName: "speaker.wave.3")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
    }

    private func noiseIcon(for type: NoiseType) -> String {
        switch type {
        case .white: return "waveform"
        case .pink: return "waveform.path.badge.plus"
        case .brown: return "waveform.circle"
        case .rain: return "cloud.rain"
        case .ocean: return "waveform.path.ecg"
        }
    }

    // MARK: - Computed Properties

    private var progress: Double {
        guard engine.currentPhase.duration > 0 else { return 0 }
        return 1.0 - (engine.remainingTime / engine.currentPhase.duration)
    }

    private var timeDisplay: String {
        let minutes = Int(engine.remainingTime) / 60
        let seconds = Int(engine.remainingTime) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private var phaseLabel: String {
        switch engine.currentPhase {
        case .work:
            return String(localized: "phase.work")
        case .shortBreak:
            return String(localized: "phase.shortBreak")
        case .longBreak:
            return String(localized: "phase.longBreak")
        }
    }

    private var phaseColor: Color {
        switch engine.currentPhase {
        case .work:
            return Color.orange
        case .shortBreak, .longBreak:
            return Color.green
        }
    }

    private var startIcon: String {
        switch engine.state {
        case .idle, .paused:
            return "play.fill"
        case .running:
            return "pause.fill"
        }
    }

    private func startAction() {
        switch engine.state {
        case .idle:
            engine.start()
        case .paused:
            engine.resume()
        case .running:
            engine.pause()
        }
    }
}
