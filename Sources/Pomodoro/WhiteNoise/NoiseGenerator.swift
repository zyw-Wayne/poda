import AVFoundation

/// Playback bookkeeping for the noise engine, kept apart from `AVAudioEngine`
/// so the transitions can be tested without an audio device.
///
/// `generation` invalidates pending re-schedules: the completion handler that
/// re-arms the looping file runs on the audio thread, and it must not restart
/// playback that has already been stopped.
struct NoisePlaybackState {
    private(set) var isPlaying = false
    private(set) var generation: UInt64 = 0

    mutating func start() {
        isPlaying = true
    }

    /// Invalidates pending re-schedules. Always safe to call, including when
    /// nothing is playing.
    mutating func stop() {
        generation &+= 1
        isPlaying = false
    }

    /// Whether a completion callback carrying `callbackGeneration` may re-arm.
    func shouldReschedule(from callbackGeneration: UInt64) -> Bool {
        isPlaying && callbackGeneration == generation
    }
}

/// Plays bundled audio files by scheduling the file directly (no in-memory buffer).
/// Uses `scheduleFile` + re-schedule on completion instead of `.loops` + buffer,
/// keeping memory usage at ~16KB page cache instead of ~53MB PCM buffer.
final class NoiseGenerator: ObservableObject {
    static let shared = NoiseGenerator()

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var playback = NoisePlaybackState()
    /// Guards the rebuild triggered by an output-device change against
    /// re-entering itself while the new engine starts.
    private var isRebuilding = false
    private var configObserver: NSObjectProtocol?

    var isPlaying: Bool { playback.isPlaying }
    private(set) var currentType: NoiseType = .forest
    private(set) var currentVolume: Double = 0.5
    private var volume: Double = 0.5

    func play(type: NoiseType, volume: Double = 0.5) {
        self.volume = volume
        currentVolume = volume

        // Same source already running: only adjust the level.
        if playback.isPlaying, playerNode != nil, type == currentType {
            playerNode?.volume = Float(volume)
            return
        }
        if playback.isPlaying || playerNode != nil {
            stop()
        }

        currentType = type
        playback.start()
        setupAudioEngine()
        scheduleFile(type)
        playerNode?.volume = Float(volume)
        playerNode?.play()
    }

    func stop() {
        // Invalidate pending re-schedules before tearing the node down: the
        // completion handler runs on the audio thread and would otherwise see
        // the pre-stop generation.
        playback.stop()
        playerNode?.stop()
        audioEngine?.stop()
        removeConfigurationObserver()
        audioEngine = nil
        playerNode = nil
    }

    func setVolume(_ volume: Double) {
        self.volume = max(0, min(1, volume))
        currentVolume = self.volume
        playerNode?.volume = Float(self.volume)
    }

    // MARK: - Private

    private func setupAudioEngine() {
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        if let url = Bundle.main.url(forResource: currentType.fileName, withExtension: "aac"),
           let file = try? AVAudioFile(forReading: url) {
            engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
        }
        do {
            try engine.start()
        } catch {
            playback.stop()
            return
        }
        audioEngine = engine
        playerNode = player
        observeConfigurationChanges()
    }

    /// Schedules the audio file. On completion, re-schedules only if the
    /// generation still matches, and only on the main thread — `playback` is
    /// owned by the main thread.
    private func scheduleFile(_ type: NoiseType) {
        guard let url = Bundle.main.url(forResource: type.fileName, withExtension: "aac"),
              let file = try? AVAudioFile(forReading: url) else { return }
        let generation = playback.generation
        playerNode?.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.playback.shouldReschedule(from: generation) else { return }
                self.scheduleFile(self.currentType)
            }
        }
    }

    /// Switching output device (headphones, display speakers) invalidates the
    /// engine graph. Without this the noise silently stops while the UI still
    /// shows it as playing.
    private func observeConfigurationChanges() {
        removeConfigurationObserver()
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: audioEngine, queue: .main
        ) { [weak self] _ in
            self?.rebuildAfterConfigurationChange()
        }
    }

    private func removeConfigurationObserver() {
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
            self.configObserver = nil
        }
    }

    private func rebuildAfterConfigurationChange() {
        guard playback.isPlaying, !isRebuilding else { return }
        isRebuilding = true
        defer { isRebuilding = false }

        let type = currentType
        let level = volume
        playerNode?.stop()
        audioEngine?.stop()
        removeConfigurationObserver()
        audioEngine = nil
        playerNode = nil

        setupAudioEngine()
        guard playerNode != nil else {
            playback.stop()
            return
        }
        scheduleFile(type)
        playerNode?.volume = Float(level)
        playerNode?.play()
    }
}

extension NoiseType {
    var fileName: String {
        switch self {
        case .forest:       return "forest"
        case .campfire:     return "campfire"
        case .stream:       return "stream"
        case .thunderstorm: return "thunderstorm"
        case .ocean:        return "ocean"
        }
    }
}
