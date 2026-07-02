import SwiftUI

/// Main pomodoro timer view displayed in the menu bar dropdown.
struct PomodoroView: View {
    @ObservedObject private var engine = PomodoroEngine.shared
    @StateObject private var settings = PomodoroSettings.shared
    private let noiseGenerator = NoiseGenerator.shared
    @ObservedObject private var musicPlayer = MusicPlayer.shared
    @State private var selectedNoise: NoiseType? = nil
    @State private var savedNoise: (type: NoiseType, volume: Double)? = nil
    @State private var savedMusic: String? = nil
    @AppStorage("sharedVolume") private var volume: Double = 0.3
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 12) {
            if showSettings {
                // --- Settings content ---
                settingsSection
                    .frame(height: 295, alignment: .top)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                // --- Timer + Audio content ---
                VStack(spacing: 12) {
                    // --- Timer ring ---
                    ZStack {
                        Circle().stroke(lineWidth: 6).foregroundStyle(Color.gray.opacity(0.15))
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(style: StrokeStyle(lineWidth: 6, lineCap: .round))
                            .foregroundStyle(phaseColor).rotationEffect(.degrees(-90))
                        VStack(spacing: 1) {
                            Text(phaseLabel).font(.system(size: 10, weight: .medium)).foregroundStyle(phaseColor)
                            Text(timeDisplay).font(.system(size: 24, weight: .medium, design: .monospaced))
                        }
                    }
                    .frame(width: 100, height: 100)

                    // --- Control buttons ---
                    HStack(spacing: 16) {
                        Button(action: resetAll) {
                            Image(systemName: "arrow.counterclockwise").font(.body)
                        }
                        .disabled(engine.state == .idle && engine.currentPhase == .work)
                        .pointingCursor()

                        Button(action: toggleTimer) {
                            Image(systemName: engine.state == .running ? "pause.fill" : "play.fill")
                                .font(.title3).frame(width: 36, height: 36)
                                .background(phaseColor.opacity(0.2), in: Circle())
                        }
                        .pointingCursor()

                        Button(action: { engine.skip() }) {
                            Image(systemName: "forward.fill").font(.body)
                        }
                        .pointingCursor()
                    }

                    // --- Cycle dots ---
                    HStack(spacing: 6) {
                        ForEach(0..<settings.cyclesBeforeLongBreak, id: \.self) { i in
                            Circle()
                                .fill(i < engine.cycleCount ? phaseColor : Color.gray.opacity(0.2))
                                .frame(width: 6, height: 6)
                        }
                    }

                    Divider()

                    // --- Audio section ---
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
                                .pointingCursor()
                            }
                        }

                        HStack(spacing: 8) {
                            Button(action: toggleMusic) {
                                Image(systemName: musicPlayer.isPlaying ? "stop.fill" : "music.note")
                                    .font(.caption)
                                    .foregroundStyle(musicPlayer.isPlaying ? Color.green : Color.secondary)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                            .help("音乐")
                            .pointingCursor()

                            if musicPlayer.isPlaying {
                                Button(action: { musicPlayer.skip() }) {
                                    Image(systemName: "forward.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 16, height: 16)
                                }
                                .buttonStyle(.plain)
                                .help("下一首")
                                .pointingCursor()
                            }

                            Image(systemName: "speaker.fill").font(.caption2).foregroundStyle(.secondary)
                            Slider(value: $volume, in: 0...0.6)
                                .onChange(of: volume) { _, n in
                                    noiseGenerator.setVolume(n)
                                    musicPlayer.setVolume(n)
                                }
                                .frame(maxWidth: 100)
                            Image(systemName: "speaker.wave.3.fill").font(.caption2).foregroundStyle(.secondary)
                        }
                        // Now playing
                        if musicPlayer.isPlaying, let song = musicPlayer.currentSong {
                            Text(song.fileExtensionStripped).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                .padding(.top, 16)
                .frame(height: 295, alignment: .top)
                .transition(.opacity.combined(with: .move(edge: .leading)))
            }

            Divider()

            // --- Bottom bar: settings + quit ---
            HStack(spacing: 12) {
                Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showSettings.toggle() } }) {
                    HStack(spacing: 4) {
                        Image(systemName: showSettings ? "arrow.left" : "gearshape").font(.caption)
                        Text(showSettings ? "返回" : "设置").font(.caption)
                    }
                    .foregroundStyle(showSettings ? Color.blue : Color.secondary)
                }
                .buttonStyle(.plain)
                .pointingCursor()

                Spacer()

                Button(action: { NSApplication.shared.terminate(nil) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "power").font(.caption)
                        Text("退出").font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .pointingCursor()
            }
        }
        .padding(12)
        .frame(width: 240)
        .animation(.easeInOut(duration: 0.2), value: showSettings)
        .onAppear {
            NotificationManager.shared.requestPermission()
            if noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
                savedNoise = (noiseGenerator.currentType, volume)
                let v = noiseGenerator.currentVolume
                if volume != v { volume = v }
            }
        }
        // Auto-pause/resume noise and music with timer state
        .onChange(of: engine.state) { _, newState in
            if newState == .paused || newState == .idle {
                // Save and stop noise
                if let noise = selectedNoise {
                    savedNoise = (noise, volume)
                    noiseGenerator.stop(); selectedNoise = nil
                }
                // Save and stop music
                if musicPlayer.isPlaying {
                    savedMusic = musicPlayer.currentSong
                    musicPlayer.stop()
                }
            } else if newState == .running {
                // Restore noise
                if let saved = savedNoise {
                    selectedNoise = saved.type
                    noiseGenerator.play(type: saved.type, volume: saved.volume)
                    savedNoise = nil
                }
                // Restore music
                if savedMusic != nil {
                    musicPlayer.play()
                    savedMusic = nil
                }
            }
        }
        // Auto-pause/resume with phase changes (breaks)
        // 休息时自动暂停（可配置）
        .onChange(of: engine.currentPhase) { _, newPhase in
            let stopOnBreak = settings.stopAudioOnBreak
            if newPhase == .work {
                // 切回专注：恢复之前暂停的音频
                if let saved = savedNoise {
                    selectedNoise = saved.type
                    noiseGenerator.play(type: saved.type, volume: saved.volume)
                    savedNoise = nil
                }
                if savedMusic != nil {
                    musicPlayer.play(); savedMusic = nil
                }
            } else if stopOnBreak {
                // 切到休息：暂停音频
                if let noise = selectedNoise {
                    savedNoise = (noise, volume)
                    noiseGenerator.stop(); selectedNoise = nil
                }
                if musicPlayer.isPlaying {
                    savedMusic = musicPlayer.currentSong
                    musicPlayer.stop()
                }
            }
        }
    }

    // MARK: - Reset

    private func resetAll() {
        engine.reset()
        noiseGenerator.stop()
        musicPlayer.stop()
        selectedNoise = nil
        savedNoise = nil
        savedMusic = nil
    }

    // MARK: - Music Toggle

    private func toggleMusic() {
        if musicPlayer.isPlaying {
            musicPlayer.stop()
            savedMusic = nil
        } else {
            if musicPlayer.songCount == 0 {
                musicPlayer.pickFolder()
            }
            if musicPlayer.songCount > 0 {
                // Stop noise first (mutual exclusion)
                if selectedNoise != nil {
                    savedNoise = nil
                    noiseGenerator.stop(); selectedNoise = nil
                }
                musicPlayer.play()
            }
        }
    }

    // MARK: - Noise Toggle

    private func toggleNoise(_ type: NoiseType) {
        if selectedNoise == type {
            noiseGenerator.stop(); selectedNoise = nil; savedNoise = nil
        } else {
            // Stop music first (mutual exclusion)
            if musicPlayer.isPlaying {
                musicPlayer.stop(); savedMusic = nil
            }
            selectedNoise = type
            noiseGenerator.play(type: type, volume: volume)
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
        VStack(spacing: 4) {
            // Header - centered
            HStack {
                Spacer()
                Image("icon")
                    .resizable()
                    .frame(width: 28, height: 28)
                Text("Poda").font(.system(size: 14, weight: .semibold))
                Text("v1.0").font(.caption).foregroundStyle(.secondary)
                Spacer()
            }

            Divider()

            // Duration section
            sectionLabel("时长")
            settingRow(label: "专注", value: $settings.workMinutes, suffix: "分钟", range: 1...99)
            settingRow(label: "短休息", value: $settings.shortBreakMinutes, suffix: "分钟", range: 1...60)
            settingRow(label: "长休息", value: $settings.longBreakMinutes, suffix: "分钟", range: 1...99)
            settingRow(label: "长休息周期", value: $settings.cyclesBeforeLongBreak, suffix: "轮", range: 1...20)

            Divider()

            // Audio section
            sectionLabel("音频")
            Toggle(isOn: $settings.stopAudioOnBreak) {
                Text("休息时暂停").font(.caption)
            }
            .toggleStyle(.switch)

            HStack {
                Text("音乐文件夹").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(action: { musicPlayer.pickFolder() }) {
                    Text(musicPlayer.musicFolder.isEmpty ? "选择..." : "更改")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
                .pointingCursor()
            }
            if !musicPlayer.musicFolder.isEmpty {
                Text(musicPlayer.musicFolder)
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }

            Spacer(minLength: 4)

            Divider()

            // Footer link
            Link(destination: URL(string: "https://github.com/zyw-Wayne/poda")!) {
                HStack(spacing: 4) {
                    Image(systemName: "link").font(.caption2)
                    Text("github.com/zyw-Wayne/poda").font(.caption2)
                }
            }
            .pointingCursor()
        }
        .padding(.vertical, 6)
    }

    private func sectionLabel(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.top, 2)
    }

    private func settingRow(label: String, value: Binding<Int>, suffix: String, range: ClosedRange<Int>) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Stepper("\(value.wrappedValue) \(suffix)", value: value, in: range)
                .font(.caption)
                .onChange(of: value.wrappedValue) { _, _ in
                    if engine.state == .idle { engine.reset() }
                }
        }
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
        let m = Int(engine.remainingTime) / 60
        let s = Int(engine.remainingTime) % 60
        return String(format: "%02d:%02d", m, s)
    }

    private var phaseColor: Color {
        switch engine.currentPhase {
        case .work:              return .orange
        case .shortBreak, .longBreak: return .green
        }
    }
}

// MARK: - Pointing Hand Cursor

private struct PointingCursor: ViewModifier {
    func body(content: Content) -> some View {
        content.onHover { inside in
            if inside { NSCursor.pointingHand.push() }
            else { NSCursor.pop() }
        }
    }
}

extension View {
    fileprivate func pointingCursor() -> some View {
        modifier(PointingCursor())
    }
}

// MARK: - String Helpers

private extension String {
    var fileExtensionStripped: String {
        (self as NSString).deletingPathExtension
    }
}
