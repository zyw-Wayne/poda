import AVFoundation

/// Plays bundled audio files by scheduling the file directly (no in-memory buffer).
/// Uses `scheduleFile` + re-schedule on completion instead of `.loops` + buffer,
/// keeping memory usage at ~16KB page cache instead of ~53MB PCM buffer.
final class NoiseGenerator: ObservableObject {
    static let shared = NoiseGenerator()

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private(set) var isPlaying = false
    private(set) var currentType: NoiseType = .forest
    private(set) var currentVolume: Double = 0.5
    private var volume: Double = 0.5
    /// Incremented each stop() to invalidate stale completion handlers.
    private var generation: UInt64 = 0

    func play(type: NoiseType, volume: Double = 0.5) {
        if isPlaying && type == currentType {
            self.volume = volume; currentVolume = volume; playerNode?.volume = Float(volume); return
        }
        if isPlaying && type != currentType {
            stop()
            currentType = type; self.volume = volume; currentVolume = volume
            isPlaying = true; setupAudioEngine(); scheduleFile(type)
            playerNode?.volume = Float(volume); playerNode?.play(); return
        }
        currentType = type; self.volume = volume; currentVolume = volume
        isPlaying = true; setupAudioEngine()
        scheduleFile(type)
        playerNode?.volume = Float(volume); playerNode?.play()
    }

    func stop() {
        guard let pn = playerNode, let eng = audioEngine else { return }
        pn.stop(); eng.stop(); audioEngine = nil; playerNode = nil
        isPlaying = false; generation &+= 1
    }

    func setVolume(_ volume: Double) {
        self.volume = max(0, min(1, volume))
        currentVolume = self.volume; playerNode?.volume = Float(self.volume)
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
        do { try engine.start() } catch { isPlaying = false; return }
        audioEngine = engine; playerNode = player
    }

    /// Schedules the audio file. On completion, re-schedules only if generation matches.
    private func scheduleFile(_ type: NoiseType) {
        guard let url = Bundle.main.url(forResource: type.fileName, withExtension: "aac"),
              let file = try? AVAudioFile(forReading: url) else { return }
        let gen = generation
        playerNode?.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            guard let self, self.isPlaying, self.generation == gen else { return }
            self.scheduleFile(self.currentType)
        }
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
