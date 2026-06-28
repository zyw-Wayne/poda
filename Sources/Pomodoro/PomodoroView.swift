import SwiftUI

/// Main pomodoro timer view displayed in the menu bar dropdown.
struct PomodoroView: View {
    @StateObject private var engine = PomodoroEngine()
    private let noiseGenerator = NoiseGenerator.shared
    @State private var selectedNoise: NoiseType? = nil
    @State private var savedNoise: (type: NoiseType, volume: Double)? = nil
    @State private var noiseVolume: Double = 0.5

    var body: some View {
        VStack(spacing: 12) {
            // --- Top row: phase label + timer ring ---
            VStack(spacing: 4) {
                Text(phaseLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ZStack {
                    Circle()
                        .stroke(lineWidth: 6)
                        .foregroundStyle(Color.gray.opacity(0.15))

                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .foregroundStyle(phaseColor)
                        .rotationEffect(.degrees(-90))

                    Text(timeDisplay)
                        .font(.system(size: 28, weight: .medium, design: .monospaced))
                }
                .frame(width: 100, height: 100)
            }

            // --- Control buttons: horizontal row ---
            HStack(spacing: 16) {
                Button(action: { engine.reset() }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.body)
                }
                .disabled(engine.state == .idle && engine.currentPhase == .work)

                Button(action: toggleTimer) {
                    Image(systemName: engine.state == .running ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 36, height: 36)
                        .background(phaseColor.opacity(0.2), in: Circle())
                }

                Button(action: { engine.skip() }) {
                    Image(systemName: "forward.fill")
                        .font(.body)
                }
            }

            // --- Cycle dots ---
            HStack(spacing: 6) {
                ForEach(0..<AppConstants.Pomodoro.cyclesBeforeLongBreak, id: \.self) { i in
                    Circle()
                        .fill(i < engine.cycleCount ? phaseColor : Color.gray.opacity(0.2))
                        .frame(width: 6, height: 6)
                }
            }

            Divider()

            // --- Noise controls: horizontal row ---
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    ForEach(NoiseType.allCases) { type in
                        Button(action: { toggleNoise(type) }) {
                            Image(systemName: noiseIcon(for: type))
                                .font(.caption)
                                .foregroundStyle(selectedNoise == type ? Color.blue : Color.secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: "speaker.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Slider(value: $noiseVolume, in: 0...1)
                        .onChange(of: noiseVolume) { _, newValue in
                            noiseGenerator.setVolume(newValue)
                        }
                        .frame(maxWidth: 120)
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Button(action: { NSApplication.shared.terminate(nil) }) {
                HStack(spacing: 6) {
                    Image(systemName: "power")
                        .font(.caption)
                    Text("退出 Poda")
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .frame(width: 200)
        .onAppear {
            NotificationManager.shared.requestPermission()
            // 同步噪音状态：如果噪音正在播放，恢复 UI 选中状态
            if noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
                savedNoise = (noiseGenerator.currentType, noiseVolume)
                // 同步音量滑块
                let currentVol = noiseGenerator.currentVolume
                if noiseVolume != currentVol {
                    noiseVolume = currentVol
                }
            }
        }
        // Bug: 弹窗关闭时不停噪音——噪音独立于 view 生命周期
        // Bug 4: 暂停时保存噪音状态并停止，恢复时重新播放
        .onChange(of: engine.state) { _, newState in
            if newState == .paused || newState == .idle {
                if let noise = selectedNoise {
                    savedNoise = (noise, noiseVolume)
                    noiseGenerator.stop()
                    selectedNoise = nil
                }
            } else if newState == .running {
                if let saved = savedNoise {
                    selectedNoise = saved.type
                    noiseGenerator.play(type: saved.type, volume: saved.volume)
                    savedNoise = nil
                }
            }
        }
    }

    // MARK: - Noise Toggle

    private func toggleNoise(_ type: NoiseType) {
        if selectedNoise == type {
            noiseGenerator.stop()
            selectedNoise = nil
            savedNoise = nil
        } else {
            selectedNoise = type
            noiseGenerator.play(type: type, volume: noiseVolume)
            savedNoise = nil
        }
    }

    private func noiseIcon(for type: NoiseType) -> String {
        switch type {
        case .white: return "waveform"
        case .pink:  return "waveform.path.badge.plus"
        case .brown: return "waveform.circle"
        case .rain:  return "cloud.rain"
        case .ocean: return "waveform.path.ecg"
        }
    }

    // MARK: - Timer Toggle

    private func toggleTimer() {
        switch engine.state {
        case .idle:    engine.start()
        case .paused:  engine.resume()
        case .running: engine.pause()
        }
    }

    // MARK: - Computed Properties

    /// Bug 1 fix: 直接返回中文，跳过 xcstrings 资源加载
    private var phaseLabel: String {
        switch engine.currentPhase {
        case .work:      return "专注"
        case .shortBreak: return "短休息"
        case .longBreak:  return "长休息"
        }
    }

    private var progress: Double {
        guard engine.currentPhase.duration > 0 else { return 0 }
        return 1.0 - (engine.remainingTime / engine.currentPhase.duration)
    }

    private var timeDisplay: String {
        let minutes = Int(engine.remainingTime) / 60
        let seconds = Int(engine.remainingTime) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private var phaseColor: Color {
        switch engine.currentPhase {
        case .work:              return .orange
        case .shortBreak, .longBreak: return .green
        }
    }
}
