import SwiftUI

/// Main pomodoro timer view displayed in the menu bar dropdown.
struct PomodoroView: View {
    @ObservedObject private var engine = PomodoroEngine.shared
    @StateObject private var settings = PomodoroSettings.shared
    private let noiseGenerator = NoiseGenerator.shared
    @State private var selectedNoise: NoiseType? = nil
    @State private var savedNoise: (type: NoiseType, volume: Double)? = nil
    @State private var noiseVolume: Double = 0.5
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 12) {
            // --- Timer ring (phase label inside) ---
            ZStack {
                Circle()
                    .stroke(lineWidth: 6)
                    .foregroundStyle(Color.gray.opacity(0.15))
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .foregroundStyle(phaseColor)
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(phaseLabel)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(phaseColor)
                    Text(timeDisplay)
                        .font(.system(size: 24, weight: .medium, design: .monospaced))
                }
            }
            .frame(width: 100, height: 100)

            // --- Control buttons ---
            HStack(spacing: 16) {
                Button(action: {
                    engine.reset()
                    noiseGenerator.stop()
                    selectedNoise = nil
                    savedNoise = nil
                }) {
                    Image(systemName: "arrow.counterclockwise").font(.body)
                }
                .disabled(engine.state == .idle && engine.currentPhase == .work)

                Button(action: toggleTimer) {
                    Image(systemName: engine.state == .running ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 36, height: 36)
                        .background(phaseColor.opacity(0.2), in: Circle())
                }

                Button(action: { engine.skip() }) {
                    Image(systemName: "forward.fill").font(.body)
                }
            }

            // --- Cycle dots ---
            HStack(spacing: 6) {
                ForEach(0..<PomodoroSettings.shared.cyclesBeforeLongBreak, id: \.self) { i in
                    Circle()
                        .fill(i < engine.cycleCount ? phaseColor : Color.gray.opacity(0.2))
                        .frame(width: 6, height: 6)
                }
            }

            // --- Settings (collapsible, animated) ---
            if showSettings {
                settingsSection
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Divider()

            // --- Noise controls ---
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
                    Image(systemName: "speaker.fill").font(.caption2).foregroundStyle(.secondary)
                    Slider(value: $noiseVolume, in: 0...0.6)
                        .onChange(of: noiseVolume) { _, newValue in noiseGenerator.setVolume(newValue) }
                        .frame(maxWidth: 120)
                    Image(systemName: "speaker.wave.3.fill").font(.caption2).foregroundStyle(.secondary)
                }
            }

            Divider()

            // --- Bottom bar: settings toggle + quit ---
            HStack(spacing: 12) {
                Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showSettings.toggle() } }) {
                    HStack(spacing: 4) {
                        Image(systemName: "gearshape")
                            .font(.caption)
                        Text("时长")
                            .font(.caption)
                    }
                    .foregroundStyle(showSettings ? Color.blue : Color.secondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: { NSApplication.shared.terminate(nil) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "power")
                            .font(.caption)
                        Text("退出")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(width: 220)
        .animation(.easeInOut(duration: 0.2), value: showSettings)
        .onAppear {
            NotificationManager.shared.requestPermission()
            if noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
                savedNoise = (noiseGenerator.currentType, noiseVolume)
                let currentVol = noiseGenerator.currentVolume
                if noiseVolume != currentVol { noiseVolume = currentVol }
            }
        }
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
        // 专注时开白噪音，休息时自动暂停，下个专注自动恢复
        .onChange(of: engine.currentPhase) { _, newPhase in
            if newPhase == .work {
                // 切回专注：恢复之前休息时暂停的噪音
                if let saved = savedNoise {
                    selectedNoise = saved.type
                    noiseGenerator.play(type: saved.type, volume: saved.volume)
                    savedNoise = nil
                }
            } else {
                // 切到休息：暂停噪音，保存状态
                if let noise = selectedNoise {
                    savedNoise = (noise, noiseVolume)
                    noiseGenerator.stop()
                    selectedNoise = nil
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
        case .forest:       return "tree.fill"
        case .campfire:     return "flame.fill"
        case .stream:       return "drop.fill"
        case .thunderstorm: return "cloud.bolt.rain.fill"
        case .ocean:        return "waveform.path.ecg"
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

    // MARK: - Settings

    @ViewBuilder
    private var settingsSection: some View {
        VStack(spacing: 6) {
            settingRow(label: "专注", value: $settings.workMinutes, suffix: "分钟", range: 1...99)
            settingRow(label: "短休息", value: $settings.shortBreakMinutes, suffix: "分钟", range: 1...60)
            settingRow(label: "长休息", value: $settings.longBreakMinutes, suffix: "分钟", range: 1...99)
            settingRow(label: "长休息周期", value: $settings.cyclesBeforeLongBreak, suffix: "轮", range: 1...20)
        }
        .padding(.vertical, 4)
    }

    private func settingRow(label: String, value: Binding<Int>, suffix: String, range: ClosedRange<Int>) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Stepper("\(value.wrappedValue) \(suffix)", value: value, in: range)
                .font(.caption)
                .onChange(of: value.wrappedValue) { _, _ in resetIfIdle() }
        }
    }

    private func resetIfIdle() {
        if engine.state == .idle { engine.reset() }
    }

    // MARK: - Computed Properties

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
