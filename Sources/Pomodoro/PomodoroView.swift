import SwiftUI

/// Main pomodoro timer view displayed in the menu bar dropdown.
struct PomodoroView: View {
    @ObservedObject private var engine = PomodoroEngine.shared
    @StateObject private var settings = PomodoroSettings.shared
    private let noiseGenerator = NoiseGenerator.shared
    @ObservedObject private var musicPlayer = MusicPlayer.shared
    @State private var selectedNoise: NoiseType? = nil
    @State private var volume: Double = MusicPlayer.shared.sharedVolume
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: PodaTheme.Metrics.sectionSpacing) {
            if showSettings {
                // --- Settings content ---
                settingsSection
                    .transition(.move(edge: .trailing))
            } else {
                timerSection
                    .frame(maxHeight: .infinity, alignment: .center)
                    .transition(.move(edge: .leading))
            }

            // The panel keeps the settings height in both pages; the spacer
            // absorbs the difference so the bottom bar never shifts.
            Spacer(minLength: 0)

            Divider()

            // --- Bottom bar: settings + quit ---
            HStack(spacing: 12) {
                Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showSettings.toggle() } }) {
                    HStack(spacing: 4) {
                        Image(systemName: showSettings ? "arrow.left" : "gearshape").font(.caption)
                        Text(showSettings ? "返回" : "设置").font(.caption)
                    }
                    .foregroundStyle(showSettings ? PodaTheme.Palette.work : Color.secondary)
                }
                .buttonStyle(PodaTextButtonStyle())
                .pointingCursor()

                Spacer()

                Button(action: { NSApplication.shared.terminate(nil) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "power").font(.caption)
                        Text("退出").font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(PodaTextButtonStyle())
                .pointingCursor()
            }
        }
        .padding(PodaTheme.Metrics.panelPadding)
        .frame(width: PodaTheme.Metrics.panelWidth)
        .frame(height: PodaTheme.Metrics.panelHeight)
        .animation(.easeInOut(duration: 0.2), value: showSettings)
        .onAppear {
            NotificationManager.shared.requestPermission()
            // Lazily enumerates the saved folder so the footer can show a count
            // without scanning the disk at launch.
            musicPlayer.prepare()
            if noiseGenerator.isPlaying {
                selectedNoise = noiseGenerator.currentType
                let v = noiseGenerator.currentVolume
                if volume != v { volume = v }
            }
        }
        // Playback starts on its own when the folder scan lands, so the noise
        // highlight has to clear without a button press.
        .onChange(of: musicPlayer.isPlaying) { _, playing in
            if playing { selectedNoise = nil }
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
                }
                .buttonStyle(PodaCircleButtonStyle(size: PodaTheme.Metrics.secondaryButton))
                .disabled(engine.state == .idle && engine.currentPhase == .work)
                .opacity(engine.state == .idle && engine.currentPhase == .work ? 0.35 : 1)
                .pointingCursor()

                Button(action: toggleTimer) {
                    Image(systemName: engine.state == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(PodaCircleButtonStyle(size: PodaTheme.Metrics.primaryButton,
                                                   fill: phaseColor))
                .pointingCursor()

                Button(action: { engine.skip() }) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(PodaCircleButtonStyle(size: PodaTheme.Metrics.secondaryButton))
                .pointingCursor()
            }

            cycleIndicator

            audioSection
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity)
    }

    /// Progress through the current long-break cycle. Dials fit up to 12 phases
    /// (12 × 7pt + 11 × 6pt = 150pt inside 236pt of usable width); beyond that a
    /// counter replaces them, because 20 dots would overflow the panel.
    @ViewBuilder
    private var cycleIndicator: some View {
        let cycles = settings.safeCyclesBeforeLongBreak
        if cycles > 12 {
            Text("\(engine.completedInCycle)/\(cycles)")
                .font(PodaTheme.Typography.micro)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        } else {
            HStack(spacing: 6) {
                ForEach(0..<cycles, id: \.self) { i in
                    Circle()
                        .fill(i < engine.completedInCycle ? phaseColor : PodaTheme.Palette.inactiveDot)
                        .frame(width: 7, height: 7)
                }
            }
        }
    }

    private var audioSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(NoiseType.allCases) { type in
                    Button(action: { toggleNoise(type) }) {
                        Image(systemName: noiseIcon(for: type))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(selectedNoise == type ? phaseColor : Color.secondary)
                    }
                    .buttonStyle(PodaIconButtonStyle(
                        width: PodaTheme.Metrics.noiseButtonWidth,
                        height: PodaTheme.Metrics.noiseButtonHeight,
                        selectedTint: selectedNoise == type ? phaseColor : nil
                    ))
                    .pointingCursor()
                }
            }

            HStack(spacing: 8) {
                Button(action: toggleMusic) {
                    Image(systemName: musicPlayer.isPlaying ? "stop.fill" : "music.note")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(musicPlayer.isPlaying ? phaseColor : Color.secondary)
                }
                .buttonStyle(PodaIconButtonStyle(
                    width: 26, height: 26, cornerRadius: 13,
                    selectedTint: musicPlayer.isPlaying ? phaseColor : nil
                ))
                .help("音乐")
                .pointingCursor()

                if musicPlayer.isPlaying {
                    Button(action: { musicPlayer.skip() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(PodaIconButtonStyle(width: 22, height: 26, cornerRadius: 6))
                    .help("下一首")
                    .pointingCursor()
                }

                Image(systemName: "speaker.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                Slider(value: $volume, in: 0...0.6) { editing in
                    // Persist once when the drag ends: binding @AppStorage
                    // directly wrote through cfprefsd on every drag event.
                    guard !editing else { return }
                    musicPlayer.setSharedVolume(volume)
                }
                .tint(phaseColor)
                .onChange(of: volume) { _, newValue in
                    noiseGenerator.setVolume(newValue)
                    musicPlayer.setVolume(newValue)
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
            if musicPlayer.musicFolder.isEmpty {
                // Playback starts from the scan completion once a folder is picked.
                musicPlayer.pickFolder()
                return
            }
            // Stop noise first (mutual exclusion)
            if selectedNoise != nil {
                noiseGenerator.stop(); selectedNoise = nil
            }
            // Manual play takes over: don't let an older auto-restore override it
            engine.clearAudioRestoreState()
            musicPlayer.play()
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
        VStack(alignment: .leading, spacing: 8) {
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
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(PodaTheme.Typography.sectionTitle)
                .foregroundStyle(.secondary)
                .padding(.leading, 2)
            VStack(alignment: .leading, spacing: 7) {
                content()
            }
            .padding(8)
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
        // Uses the duration snapshotted when the phase started, so editing the
        // settings mid-phase does not make the ring jump.
        guard engine.phaseDuration > 0 else { return 0 }
        return 1.0 - (engine.remainingTime / engine.phaseDuration)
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
        return musicPlayer.musicFolder.isEmpty
            ? "本地音乐 · 未选择文件夹"
            : "本地音乐 · \(musicPlayer.songCount) 首"
    }
}

// MARK: - Pointing Hand Cursor

private struct PointingCursor: ViewModifier {
    func body(content: Content) -> some View {
        content
            .onHover { inside in
                // `push()`/`pop()` are a stack, and a view that disappears while
                // hovered never delivers `onHover(false)` — e.g. hovering "next
                // track" when music stops removes the button, or closing the
                // panel under the pointer. The hand cursor then stayed stuck for
                // the whole app. `set()` is idempotent.
                (inside ? NSCursor.pointingHand : NSCursor.arrow).set()
            }
            .onDisappear { NSCursor.arrow.set() }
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
