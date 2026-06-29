import AVFoundation

/// Generates procedural noise sounds. Buffer generation runs on a dedicated
/// serial queue so the main thread is never blocked.
final class NoiseGenerator: ObservableObject {
    static let shared = NoiseGenerator()

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private(set) var isPlaying = false
    private(set) var currentType: NoiseType = .white
    private(set) var currentVolume: Double = 0.5
    private var volume: Double = 0.5

    private let sampleRate: Double = 44100
    private let channelCount: AVAudioChannelCount = 1
    /// Short buffer prevents long main-thread pauses during scheduling.
    private let bufferDuration: TimeInterval = 0.3

    /// Dedicated queue for buffer generation — never blocks main thread.
    private let noiseQueue = DispatchQueue(label: "com.poda.noise", qos: .userInitiated)

    private var format: AVAudioFormat {
        AVAudioFormat(commonFormat: .pcmFormatFloat32,
                      sampleRate: sampleRate,
                      channels: channelCount,
                      interleaved: false)!
    }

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
        // Schedule the first batch on the noise queue
        noiseQueue.async { [weak self] in
            self?.scheduleNextBuffer()
        }
        playerNode?.volume = Float(volume)
        playerNode?.play()
    }

    func stop() {
        guard let playerNode = playerNode, let engine = audioEngine else { return }
        playerNode.stop()
        engine.stop()
        audioEngine = nil
        self.playerNode = nil
        isPlaying = false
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
        engine.connect(player, to: engine.mainMixerNode, format: format)
        do { try engine.start() } catch { isPlaying = false; return }
        self.audioEngine = engine
        self.playerNode = player
    }

    /// Generates one buffer on the noise queue, then schedules the next.
    private func scheduleNextBuffer() {
        guard let playerNode = playerNode, isPlaying else { return }

        let frameCount = AVAudioFrameCount(sampleRate * bufferDuration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount
        guard let channelData = buffer.floatChannelData else { return }
        let samples = channelData[0]

        for i in 0..<Int(frameCount) {
            samples[i] = sample(for: currentType, at: i)
        }

        playerNode.scheduleBuffer(buffer) { [weak self] in
            self?.noiseQueue.async {
                self?.scheduleNextBuffer()
            }
        }
    }

    private func sample(for type: NoiseType, at index: Int) -> Float {
        switch type {
        case .white:  return whiteSample()
        case .pink:   return pinkSample()
        case .brown:  return brownSample()
        case .rain:   return rainSample(at: index)
        case .ocean:  return oceanSample(at: index)
        }
    }

    // MARK: - Noise Algorithms

    private func whiteSample() -> Float {
        Float.random(in: -1...1)
    }

    private var pinkState: [Double] = [0, 0, 0, 0, 0, 0, 0]

    private func pinkSample() -> Float {
        let w = Double.random(in: -1...1)
        pinkState[0] = 0.99886 * pinkState[0] + w * 0.0555179
        pinkState[1] = 0.99332 * pinkState[1] + w * 0.0750759
        pinkState[2] = 0.96900 * pinkState[2] + w * 0.1538520
        pinkState[3] = 0.86650 * pinkState[3] + w * 0.3104856
        pinkState[4] = 0.55000 * pinkState[4] + w * 0.5329522
        pinkState[5] = -0.7616 * pinkState[5] - w * 0.0168980
        let sum = pinkState[0] + pinkState[1] + pinkState[2] + pinkState[3] + pinkState[4] + pinkState[5] + pinkState[6] + w * 0.5362
        pinkState[6] = w * 0.115926
        return Float(sum * 0.25)
    }

    private var brownAccumulator: Double = 0

    private func brownSample() -> Float {
        let w = Double.random(in: -1...1)
        brownAccumulator = (brownAccumulator + w * 0.1) * 0.98
        brownAccumulator = max(-1, min(1, brownAccumulator))
        return Float(brownAccumulator)
    }

    private var rainPhase: Double = 0

    private func rainSample(at index: Int) -> Float {
        let pink = pinkSample()
        rainPhase += 1
        let modFreq = 3.7 + sin(rainPhase * 0.0003) * 1.2
        let mod = 0.5 + 0.5 * sin(rainPhase * modFreq * .pi / sampleRate)
        let noise = pink * Float(mod)
        let isDrop = Double.random(in: 0...1) > 0.995
        let drop = isDrop ? Float(Double.random(in: -1...1) * 0.6) : 0
        return (noise + drop) * 0.7
    }

    private var oceanPhase: Double = 0

    private func oceanSample(at index: Int) -> Float {
        oceanPhase += 1
        let t = oceanPhase / sampleRate
        let wave1 = sin(2 * .pi * 0.08 * t)
        let wave2 = sin(2 * .pi * 0.12 * t)
        let envelope = Float((wave1 + wave2) * 0.5)
        let n = Float(Double.random(in: -1...1) * 0.4 + Double(pinkSample()) * 0.4)
        return envelope * 0.6 + n * 0.4
    }
}
