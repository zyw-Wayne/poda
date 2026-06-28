import AVFoundation

/// Generates procedural noise sounds using AVAudioEngine with buffer-based scheduling.
final class NoiseGenerator: ObservableObject {
    /// Shared instance persists across view lifecycles.
    static let shared = NoiseGenerator()

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private(set) var isPlaying = false
    private(set) var currentType: NoiseType = .white
    /// Current volume level (0.0–1.0), readable from outside.
    private(set) var currentVolume: Double = 0.5
    private var volume: Double = 0.5

    // Use a fixed format so buffer generation matches engine connection
    private let sampleRate: Double = 44100
    private let channelCount: AVAudioChannelCount = 1
    private let bufferDuration: TimeInterval = 0.4

    private var format: AVAudioFormat {
        AVAudioFormat(commonFormat: .pcmFormatFloat32,
                      sampleRate: sampleRate,
                      channels: channelCount,
                      interleaved: false)!
    }

    /// Starts generating the specified noise type at the given volume.
    func play(type: NoiseType, volume: Double = 0.5) {
        if isPlaying {
            currentType = type
            self.volume = volume
            currentVolume = volume
            playerNode?.volume = Float(volume)
            return
        }

        self.currentType = type
        self.volume = volume
        currentVolume = volume
        isPlaying = true

        setupAudioEngine()
        scheduleNextBuffer()
        playerNode?.volume = Float(volume)
        playerNode?.play()
    }

    /// Stops noise playback.
    func stop() {
        guard let playerNode = playerNode, let engine = audioEngine else { return }
        playerNode.stop()
        engine.stop()
        audioEngine = nil
        self.playerNode = nil
        isPlaying = false
    }

    /// Sets the playback volume (0.0 to 1.0).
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
        engine.connect(player, to: engine.mainMixerNode, format: format)

        do {
            try engine.start()
        } catch {
            isPlaying = false
            return
        }

        self.audioEngine = engine
        self.playerNode = player
    }

    /// Generates and schedules one buffer of noise, then schedules the next on completion.
    private func scheduleNextBuffer() {
        guard let playerNode = playerNode else { return }
        guard isPlaying else { return }

        let frameCount = AVAudioFrameCount(sampleRate * bufferDuration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount

        guard let channelData = buffer.floatChannelData else { return }
        let samples = channelData[0]

        for i in 0..<Int(frameCount) {
            samples[i] = sample(for: currentType, at: i)
        }

        playerNode.scheduleBuffer(buffer) { [weak self] in
            DispatchQueue.main.async {
                self?.scheduleNextBuffer()
            }
        }
    }

    private func sample(for type: NoiseType, at index: Int) -> Float {
        switch type {
        case .white:  return Float.random(in: -1...1)
        case .pink:   return pinkSample()
        case .brown:  return brownSample()
        case .rain:   return rainSample()
        case .ocean:  return oceanSample(at: index)
        }
    }

    // MARK: - Noise Generators

    private var pinkState: [Double] = [0, 0, 0, 0, 0, 0, 0]

    /// Paul Kellet's pink (1/f) noise approximation.
    private func pinkSample() -> Float {
        let white = Double.random(in: -1...1)
        pinkState[0] = 0.99886 * pinkState[0] + white * 0.0555179
        pinkState[1] = 0.99332 * pinkState[1] + white * 0.0750759
        pinkState[2] = 0.96900 * pinkState[2] + white * 0.1538520
        pinkState[3] = 0.86650 * pinkState[3] + white * 0.3104856
        pinkState[4] = 0.55000 * pinkState[4] + white * 0.5329522
        pinkState[5] = -0.7616 * pinkState[5] - white * 0.0168980
        let sum = pinkState[0] + pinkState[1] + pinkState[2] + pinkState[3] + pinkState[4] + pinkState[5] + pinkState[6] + white * 0.5362
        pinkState[6] = white * 0.115926
        return Float(sum * 0.11)
    }

    private var brownAccumulator: Double = 0

    private func brownSample() -> Float {
        let white = Double.random(in: -1...1)
        brownAccumulator = (brownAccumulator + white * 0.02) * 0.997
        brownAccumulator = max(-1, min(1, brownAccumulator))
        return Float(brownAccumulator)
    }

    private func rainSample() -> Float {
        let pink = pinkSample()
        let impulse = Double.random(in: 0...1) > 0.985 ? Double.random(in: -1...1) * 0.4 : 0
        return Float(Double(pink) + impulse)
    }

    private func oceanSample(at index: Int) -> Float {
        let t = Double(index) / sampleRate
        let modulation = sin(2 * .pi * 0.08 * t) * 0.4
        let white = Double.random(in: -1...1) * 0.6
        return Float(modulation + white)
    }
}
