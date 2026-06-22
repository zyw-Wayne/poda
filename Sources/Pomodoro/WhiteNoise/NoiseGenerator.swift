import AVFoundation

/// Generates procedural white noise sounds using AVAudioEngine.
/// Manages audio session, node graph, and envelope shaping.
final class NoiseGenerator: ObservableObject {

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var envelope = Envelope.default
    private var isPlaying = false
    private var currentType: NoiseType = .white
    private var volume: Double = 1.0

    /// Starts generating the specified noise type at the given volume.
    func play(type: NoiseType, volume: Double = 1.0) {
        guard !isPlaying else {
            // Already playing — just update type and volume
            currentType = type
            self.volume = volume
            return
        }

        self.currentType = type
        self.volume = volume
        isPlaying = true

        setupAudioEngine()
        generateNoise()
        playerNode?.play()
    }

    /// Stops noise playback with release envelope fade-out.
    func stop() {
        guard let playerNode = playerNode, let engine = audioEngine else { return }

        // Release envelope: schedule a volume ramp
        let now = engine.currentTime
        let releaseTime = now + envelope.release
        playerNode.volumeRampAtTime(releaseTime, fromLinearGain: 0, duration: 0)

        DispatchQueue.global().asyncAfter(deadline: .now() + envelope.release) { [weak self] in
            guard let self else { return }
            playerNode.stop()
            engine.stop()
            self.audioEngine = nil
            self.playerNode = nil
            self.isPlaying = false
        }
    }

    /// Sets the playback volume (0.0 to 1.0).
    func setVolume(_ volume: Double) {
        self.volume = max(0, min(1, volume))
        playerNode?.volume = volume
    }

    // MARK: - Private

    private func setupAudioEngine() {
        let engine = AVAudioEngine()
        let playerNode = AVAudioPlayerNode()
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44100, channels: 1, interleaved: false)!

        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)

        do {
            try engine.start()
        } catch {
            // Audio engine start failure — log and disable noise
            return
        }

        self.audioEngine = engine
        self.playerNode = playerNode
    }

    private func generateNoise() {
        guard let engine = audioEngine, let playerNode = playerNode else { return }

        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        let bufferSize: AVAudioFrameCount = 4096

        do {
            let provider = AVAudioProvider { buffer, frameCount in
                guard let floatData = buffer.floatChannelData else { return }
                let channelData = floatData.pointee

                // Generate noise samples based on current type
                for i in 0..<Int(frameCount) {
                    channelData[i] = self.sample(for: self.currentType, at: i, format: format)
                }
            }

            playerNode.scheduleProceduralAudio(provider, format: format, bufferSize: bufferSize)
        } catch {
            // scheduleProceduralAudio failed — fall back to buffer-based scheduling
            generateFallbackNoise(engine: engine, playerNode: playerNode, format: format)
        }
    }

    /// Fallback noise generation using pre-generated PCM buffers.
    private func generateFallbackNoise(engine: AVAudioEngine, playerNode: AVAudioPlayerNode, format: AVAudioFormat) {
        let frameCount: AVAudioFrameCount = 44100 * 2 // 2 seconds of buffer
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!

        for frame in 0..<frameCount {
            buffer.floatChannelData![0][Int(frame)] = sample(for: currentType, at: Int(frame), format: format)
        }

        playerNode.scheduleBuffer(buffer)
    }

    private func sample(for type: NoiseType, at index: Int, format: AVAudioFormat) -> Float {
        switch type {
        case .white:
            return Float.random(in: -1...1)
        case .pink:
            // Simple approximation: integrate white noise with low-pass
            return whiteNoiseApproximation(index: index, alpha: 0.04)
        case .brown:
            // Random walk: integrate with decay
            return brownNoiseApproximation(index: index)
        case .rain:
            // Pink noise + random impulse bursts
            return pinkRainApproximation(index: index)
        case .ocean:
            // Low-frequency sine modulation of white noise
            let t = Double(index) / format.sampleRate
            return Float(sin(2 * .pi * 0.1 * t) * 0.5 + whiteNoiseApproximation(index: index, alpha: 0.1))
        }
    }

    // MARK: - Noise Approximations

    private var pinkNoiseState: [(Double, Double)] = Array(repeating: (0, 0), count: 5)

    private func whiteNoiseApproximation(index: Int, alpha: Double) -> Float {
        // Voss-McCartney algorithm for 1/f noise
        var value: Double = 0
        for i in 0..<pinkNoiseState.count {
            pinkNoiseState[i].1 += (Double.random(in: -1...1) - pinkNoiseState[i].0) * alpha
            pinkNoiseState[i].0 = pinkNoiseState[i].1
            value += pinkNoiseState[i].1
        }
        return Float(value / 3.0)
    }

    private var brownAccumulator: Double = 0

    private func brownNoiseApproximation(index: Int) -> Float {
        let white = Double.random(in: -1...1)
        brownAccumulator = brownAccumulator * 0.999 + white * 0.001
        return Float(brownAccumulator * 30.0)
    }

    private func pinkRainApproximation(index: Int) -> Float {
        let pink = whiteNoiseApproximation(index: index, alpha: 0.04)
        // Random impulse bursts on top of pink noise
        let impulse = Double.random(in: 0...1) > 0.98 ? Double.random(in: -1...1) * 3 : 0
        return Float(pink + impulse)
    }
}
