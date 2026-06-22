import Foundation

/// Defines an amplitude envelope for shaping audio over time.
public struct Envelope {

    /// The attack time in seconds (ramp from 0 to full volume).
    public let attack: TimeInterval

    /// The decay time in seconds (ramp from full to sustain volume).
    public let decay: TimeInterval

    /// The sustain level as a fraction of full volume (0.0 – 1.0).
    public let sustain: Double

    /// The release time in seconds (ramp from sustain to 0).
    public let release: TimeInterval

    /// Creates a new ADSR envelope.
    /// - Parameters:
    ///   - attack: Attack time in seconds. Defaults to 0.5.
    ///   - decay: Decay time in seconds. Defaults to 0.3.
    ///   - sustain: Sustain level between 0.0 and 1.0. Defaults to 1.0.
    ///   - release: Release time in seconds. Defaults to 0.5.
    public init(
        attack: TimeInterval = 0.5,
        decay: TimeInterval = 0.3,
        sustain: Double = 1.0,
        release: TimeInterval = 0.5
    ) {
        precondition(attack >= 0, "Attack must be non-negative.")
        precondition(decay >= 0, "Decay must be non-negative.")
        precondition(sustain >= 0.0 && sustain <= 1.0, "Sustain must be between 0.0 and 1.0.")
        precondition(release >= 0, "Release must be non-negative.")

        self.attack = attack
        self.decay = decay
        self.sustain = sustain
        self.release = release
    }

    /// Computes the envelope gain at a given time offset.
    /// - Parameter time: The time offset in seconds.
    /// - Returns: A gain value between 0.0 and 1.0.
    public func gain(at time: TimeInterval) -> Double {
        let attackEnd = attack
        let decayEnd = attackEnd + decay
        let releaseEnd = decayEnd + release

        if time < attackEnd {
            // Attack ramp.
            return time / attackEnd
        } else if time < decayEnd {
            // Decay ramp.
            let t = (time - attackEnd) / decay
            return 1.0 - t + t * sustain
        } else if time < releaseEnd {
            // Sustain.
            return sustain
        } else {
            // Release ramp.
            let t = (time - releaseEnd) * -1
            return max(0.0, t) * sustain
        }
    }
}
