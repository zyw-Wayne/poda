import SwiftUI

/// Main pomodoro timer view displayed in the menu bar dropdown.
struct PomodoroView: View {
    @ObservedObject private var engine = PomodoroEngine.shared
    @StateObject private var settings = PomodoroSettings.shared
    private let noiseGenerator = NoiseGenerator.shared
    @ObservedObject private var musicPlayer = MusicPlayer.shared
    @State private var selectedNoise: NoiseType? = nil
    @AppStorage("sharedVolume") private var volume: Double = 0.3
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: PodaTheme.Metrics.sectionSpacing) {
            if showSettings {
                // --- Settings content ---
                settingsSection
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                timerSection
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
        .padding(PodaTheme.Metrics.panelPadding)
        .frame(width: PodaTheme.Metrics.panelWidth)
        .animation(.easeInOut(duration: 0.2), value: showSettings)
        .onAppear {
            NotificationManager.shared.requestPermission()
            if noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
                let v = noiseGenerator.currentVolume
                if volume != v { volume = v }
            }
        }
        // UI-only sync: the engine owns audio pause/restore (pause/resume and
        // phase transitions), the view only mirrors the highlight state.
        .onChange(of: engine.state) { _, newState in
            if newState == .paused || newState == .idle {
                selectedNoise = nil
            } else if newState == .running, noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
            }
        }
        // Sync UI state on phase change (engine handles actual audio stop/restore)
        .onChange(of: engine.currentPhase) { _, newPhase in
            if newPhase != .work {
                selectedNoise = nil
            } else if noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
            }
        }
    }

    // MARK: - Main content

    private var timerSection: some View {
        VStack(spacing: PodaTheme.Metrics.sectionSpacing) {
            ZStack {
                Circle()
                    .stroke(PodaTheme.Palette.track, lineWidth: PodaTheme.Metrics.ringStroke)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        phaseColor,
                        style: StrokeStyle(lineWidth: PodaTheme.Metrics.ringStroke, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text(phaseLabel)
                        .font(PodaTheme.Typography.phase)
                        .foregroundStyle(phaseColor)
                    Text(timeDisplay)
                        .font(PodaTheme.Typography.timer)
                        .foregroundStyle(.primary)
                }
            }
            .frame(width: PodaTheme.Metrics.ringSize, height: PodaTheme.Metrics.ringSize)

            HStack(spacing: PodaTheme.Metrics.controlSpacing) {
                Button(action: resetAll) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: PodaTheme.Metrics.secondaryButton,
                               height: PodaTheme.Metrics.secondaryButton)
                        .background(PodaTheme.Palette.surface, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(engine.state == .idle && engine.currentPhase == .work)
                .opacity(engine.state == .idle && engine.currentPhase == .work ? 0.35 : 1)
                .pointingCursor()

                Button(action: toggleTimer) {
                    Image(systemName: engine.state == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: PodaTheme.Metrics.primaryButton,
                               height: PodaTheme.Metrics.primaryButton)
                        .background(phaseColor, in: Circle())
                }
                .buttonStyle(.plain)
                .pointingCursor()

                Button(action: { engine.skip() }) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: PodaTheme.Metrics.secondaryButton,
                               height: PodaTheme.Metrics.secondaryButton)
                        .background(PodaTheme.Palette.surface, in: Circle())
                }
                .buttonStyle(.plain)
                .pointingCursor()
            }

            HStack(spacing: 6) {
                ForEach(0..<settings.cyclesBeforeLongBreak, id: \.self) { i in
                    Circle()
                        .fill(i < engine.cycleCount ? phaseColor : PodaTheme.Palette.inactiveDot)
                        .frame(width: 7, height: 7)
                }
            }

            audioSection
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity)
    }

    private var audioSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(NoiseType.allCases) { type in
                    Button(action: { toggleNoise(type) }) {
                        Image(systemName: noiseIcon(for: type))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(selectedNoise == type ? phaseColor : Color.secondary)
                            .frame(width: PodaTheme.Metrics.noiseButtonWidth,
                                   height: PodaTheme.Metrics.noiseButtonHeight)
                            .background(
                                selectedNoise == type ? phaseColor.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingCursor()
                }
            }

            HStack(spacing: 8) {
                Button(action: toggleMusic) {
                    Image(systemName: musicPlayer.isPlaying ? "stop.fill" : "music.note")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(musicPlayer.isPlaying ? phaseColor : Color.secondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .help("音乐")
                .pointingCursor()

                if musicPlayer.isPlaying {
                    Button(action: { musicPlayer.skip() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 26)
                    }
                    .buttonStyle(.plain)
                    .help("下一首")
                    .pointingCursor()
                }

                Image(systemName: "speaker.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                Slider(value: $volume, in: 0...0.6)
                    .tint(phaseColor)
                    .onChange(of: volume) { _, n in
                        noiseGenerator.setVolume(n)
                        musicPlayer.setVolume(n)
                    }
                    .frame(maxWidth: .infinity)
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            // Always present so starting or stopping playback keeps the card
            // height stable; shows the source when nothing is playing.
            Text(audioStatusText)
                .font(PodaTheme.Typography.micro)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, minHeight: 12, alignment: .leading)
        }
        .podaCard()
    }

    // MARK: - Reset

    private func resetAll() {
        engine.reset()  // stops audio and clears restore state
        selectedNoise = nil
    }

    // MARK: - Music Toggle

    private func toggleMusic() {
        if musicPlayer.isPlaying {
            musicPlayer.stop()
            engine.clearAudioRestoreState()
        } else if settings.useOnlineSource {
            // 在线电台：无需选文件夹，直接拉取播放（spec §5.4）
            if selectedNoise != nil {
                noiseGenerator.stop(); selectedNoise = nil
            }
            // Manual play takes over: don't let an older auto-restore override it
            engine.clearAudioRestoreState()
            musicPlayer.play()
        } else {
            if musicPlayer.songCount == 0 {
                musicPlayer.pickFolder()
            }
            if musicPlayer.songCount > 0 {
                // Stop noise first (mutual exclusion)
                if selectedNoise != nil {
                    noiseGenerator.stop(); selectedNoise = nil
                }
                // Manual play takes over: don't let an older auto-restore override it
                engine.clearAudioRestoreState()
                musicPlayer.play()
            }
        }
    }

    // MARK: - Noise Toggle

    private func toggleNoise(_ type: NoiseType) {
        if selectedNoise == type {
            noiseGenerator.stop(); selectedNoise = nil
            engine.clearAudioRestoreState()
        } else {
            // Stop music first (mutual exclusion)
            if musicPlayer.isPlaying {
                musicPlayer.stop()
            }
            // Manual play takes over: don't let an older auto-restore override it
            engine.clearAudioRestoreState()
            selectedNoise = type
            noiseGenerator.play(type: type, volume: volume)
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PodaAppIcon(size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Poda").font(.system(size: 14, weight: .semibold))
                    Text("v1.1")
                        .font(PodaTheme.Typography.micro)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 2)

            settingsGroup("时长") {
                settingRow(label: "专注", value: $settings.workMinutes, suffix: "分钟", range: 1...99)
                settingRow(label: "短休息", value: $settings.shortBreakMinutes, suffix: "分钟", range: 1...60)
                settingRow(label: "长休息", value: $settings.longBreakMinutes, suffix: "分钟", range: 1...99)
                settingRow(label: "长休息周期", value: $settings.cyclesBeforeLongBreak, suffix: "轮", range: 1...20)
            }

            settingsGroup("音频") {
                HStack {
                    Text("休息时暂停")
                        .font(PodaTheme.Typography.body)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Spacer()
                    Toggle("", isOn: $settings.stopAudioOnBreak)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel("休息时暂停")
                }

                // 音源切换：本地音乐 / 在线电台（spec §5.3）
                Picker("音源", selection: $settings.useOnlineSource) {
                    Text("本地音乐").tag(false)
                    Text("在线电台").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if settings.useOnlineSource {
                    // 在线电台来源：雀乐（indie.cn），点击跳转官网
                    Link(destination: URL(string: "https://www.indie.cn/")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.right.square")
                                .font(.system(size: 10))
                            Text("雀乐电台 · www.indie.cn")
                                .font(PodaTheme.Typography.micro)
                        }
                    }
                    .foregroundStyle(PodaTheme.Palette.work)
                    .pointingCursor()
                } else {
                    HStack {
                        Text("音乐文件夹")
                            .font(PodaTheme.Typography.micro)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(action: { musicPlayer.pickFolder() }) {
                            Text(musicPlayer.musicFolder.isEmpty ? "选择" : "更改")
                                .font(PodaTheme.Typography.micro)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(PodaTheme.Palette.work)
                        .pointingCursor()
                    }
                    if !musicPlayer.musicFolder.isEmpty {
                        Text(musicPlayer.musicFolder)
                            .font(PodaTheme.Typography.micro)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }

            settingsGroup("关于") {
                Link(destination: URL(string: "https://github.com/zyw-Wayne/poda")!) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 10))
                        Text("github.com/zyw-Wayne/poda")
                            .font(PodaTheme.Typography.micro)
                    }
                }
                .foregroundStyle(PodaTheme.Palette.work)
                .pointingCursor()
            }
        }
        .padding(.bottom, 2)
    }

    private func settingsGroup<Content: View>(_ title: String,
                                               @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(PodaTheme.Typography.sectionTitle)
                .foregroundStyle(.secondary)
                .padding(.leading, 2)
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
            .padding(9)
            .background(
                PodaTheme.Palette.surface,
                in: RoundedRectangle(cornerRadius: PodaTheme.Metrics.cardRadius, style: .continuous)
            )
        }
    }

    private func settingRow(label: String, value: Binding<Int>, suffix: String,
                            range: ClosedRange<Int>) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(PodaTheme.Typography.body)
                .foregroundStyle(.secondary)
            Spacer()
            Stepper(value: value, in: range) {
                Text("\(value.wrappedValue) \(suffix)")
                    .font(PodaTheme.Typography.body)
                    .monospacedDigit()
                    .frame(minWidth: 54, alignment: .trailing)
            }
            .controlSize(.small)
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
        PodaTheme.accent(for: engine.currentPhase)
    }

    private var audioStatusText: String {
        if musicPlayer.isPlaying, let song = musicPlayer.currentSong {
            return song.fileExtensionStripped
        }
        if settings.useOnlineSource { return "在线电台 · 雀乐" }
        return musicPlayer.songCount > 0
            ? "本地音乐 · \(musicPlayer.songCount) 首"
            : "本地音乐 · 未选择文件夹"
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
