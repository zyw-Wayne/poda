import Foundation
import Accelerate

/// Generates procedural white-noise audio buffers.
public final class NoiseGenerator {

    /// The type of noise this generator produces.
    public let noiseType: NoiseType

    /// The envelope applied to generated audio.
    public let envelope: Envelope

    /// Sample rate in Hz. Defaults to 44100.
    public let sampleRate: Int

    /// Creates a new noise generator.
    /// - Parameters:
    ///   - noiseType: The ``NoiseType`` to generate. Defaults to `.white`.
    ///   - envelope: The ``Envelope`` to apply. Defaults to a smooth fade-in/out.
    ///   - sampleRate: Audio sample rate in Hz. Defaults to 44100.
    public init(
        noiseType: NoiseType = .white,
        envelope: Envelope = Envelope(),
        sampleRate: Int = 44100
    ) {
        self.noiseType = noiseType
        self.envelope = envelope
        self.sampleRate = sampleRate
    }

    /// Generates a buffer of audio samples.
    /// - Parameter frameCount: The number of audio frames to generate.
    /// - Returns: An array of `Float` samples in the range [-1.0, 1.0].
    public func generate(frameCount: UInt32) -> [Float] {
        var buffer = [Float](repeating: 0.0, count: Int(frameCount))

        switch noiseType {
        case .white:
            generateWhiteNoise(&buffer)
        case .pink:
            generatePinkNoise(&buffer)
        case .brown:
            generateBrownNoise(&buffer)
        }

        applyEnvelope(to: &buffer, frameCount: frameCount)
        return buffer
    }

    // MARK: - Noise Algorithms

    /// Fills the buffer with white noise (uniform random samples).
    private func generateWhiteNoise(_ buffer: inout [Float]) {
        let n = UInt32(buffer.count)
        var secHandle: vDSP_Sequence? = nil
        defer {
            if let handle = secHandle {
                vdist_destroy(handle)
            }
        }

        // Use vDSP_secdist to generate uniform random floats in (-1, 1).
        vdist_setup(&secHandle, -1.0, 1.0)
        vdist(&secHandle, &buffer, &n, 1)
    }

    /// Fills the buffer with pink noise using Paul Kellet's filter refinement.
    private func generatePinkNoise(_ buffer: inout [Float]) {
        // Start with white noise as a basis.
        var whiteBuffer = buffer
        generateWhiteNoise(&whiteBuffer)

        // Simple first-order IIR approximation for pink noise.
        var beta: Float = 0.16
        var prevR: Float = 0.0
        var prevB: Float = 0.0

        for i in whiteBuffer.indices {
            let white = whiteBuffer[i]
            let pink = (prevR + white * beta)
            prevB = pink - white * beta
            prevR = pink
            buffer[i] = prevB * 3.5
        }
    }

    /// Fills the buffer with brown (reddish) noise by integrating white noise.
    private func generateBrownNoise(_ buffer: inout [Float]) {
        var prev: Float = 0.0
        for i in buffer.indices {
            let white = buffer[i]
            prev = (prev + white) * 0.02
            buffer[i] = prev * 3.5
        }
    }

    // MARK: - Envelope Application

    /// Applies the envelope to the given audio buffer.
    private func applyEnvelope(to buffer: inout [Float], frameCount: UInt32) {
        let totalTime = envelope.attack + envelope.decay + envelope.sustain * 1.0 + envelope.release
        guard totalTime > 0 else { return }

        for i in buffer.indices {
            let time = Double(i) / Double(sampleRate)
            let gain = envelope.gain(at: time.truncatingRemainder(dividingBy: max(totalTime, 1.0)))
            buffer[i] *= Float(gain)
        }
    }
}

// MARK: - vDSP Foreign Symbols (Accelerate framework)

/// Minimum bridging declarations for vDSP sequencer-based random generation.
@_silgen_name("vdist_setup")
func vdist_setup(
    _ seq: UnsafeMutablePointer<vDSP_Sequence?>?,
    _ a: Float,
    _ b: Float
)

@_silgen_name("vdist")
func vdist(
    _ seq: UnsafeMutablePointer<vDSP_Sequence?>?,
    _ a: UnsafeMutablePointer<Float>?,
    _ n: UnsafeMutablePointer<UInt32>?,
    _ incA: Int32
)

@_silgen_name("vdist_destroy")
func vdist_destroy(_ seq: UnsafeMutablePointer<vDSP_Sequence?>?)
