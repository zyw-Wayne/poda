import AVFoundation

/// Plays bundled audio files with AVAudioPlayerNode .loops for reliable playback.
final class NoiseGenerator: ObservableObject {
    static let shared = NoiseGenerator()

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private(set) var isPlaying = false
    private(set) var currentType: NoiseType = .forest
    private(set) var currentVolume: Double = 0.5
    private var volume: Double = 0.5

    private var format: AVAudioFormat {
        AVAudioFormat(commonFormat: .pcmFormatFloat32,
                      sampleRate: 44100, channels: 1, interleaved: false)!
    }

    func play(type: NoiseType, volume: Double = 0.5) {
        if isPlaying && type == currentType {
            self.volume = volume; currentVolume = volume; playerNode?.volume = Float(volume); return
        }
        if isPlaying && type != currentType {
            currentType = type; self.volume = volume; currentVolume = volume
            playerNode?.stop(); playFile(type)
            playerNode?.volume = Float(volume); playerNode?.play(); return
        }
        currentType = type; self.volume = volume; currentVolume = volume
        isPlaying = true; setupAudioEngine()
        playFile(type)
        playerNode?.volume = Float(volume); playerNode?.play()
    }

    func stop() {
        guard let pn = playerNode, let eng = audioEngine else { return }
        pn.stop(); eng.stop(); audioEngine = nil; playerNode = nil; isPlaying = false
    }

    func setVolume(_ volume: Double) {
        self.volume = max(0, min(1, volume))
        currentVolume = self.volume; playerNode?.volume = Float(self.volume)
    }

    private func setupAudioEngine() {
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        do { try engine.start() } catch { isPlaying = false; return }
        audioEngine = engine; playerNode = player
    }

    /// Reads AAC file into buffer and schedules with .loops.
    private func playFile(_ type: NoiseType) {
        guard let url = Bundle.main.url(forResource: type.fileName, withExtension: "aac"),
              let file = try? AVAudioFile(forReading: url) else { return }
        // Use the file's native processing format — crucial for AAC compatibility.
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                         frameCapacity: AVAudioFrameCount(file.length)) else { return }
        try? file.read(into: buf)
        playerNode?.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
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
