import AVFoundation

/// ADSR envelope for smooth noise fade-in/fade-out.
struct Envelope {
    /// Time to reach full amplitude (default 200ms).
    let attack: TimeInterval
    /// Time to decay to sustain level (default 100ms).
    let decay: TimeInterval
    /// Sustained amplitude level (default 1.0).
    let sustain: Double
    /// Time to fade to zero after stop (default 500ms).
    let release: TimeInterval

    static let `default` = Envelope(attack: 0.2, decay: 0.1, sustain: 1.0, release: 0.5)

    /// Computes the gain multiplier at a given elapsed time since envelope trigger.
    func gain(at time: TimeInterval) -> Double {
        if time < attack {
            // Linear attack
            return time / attack
        } else if time < attack + decay {
            // Decay to sustain level
            let decayProgress = (time - attack) / decay
            return sustain + (1.0 - sustain) * (1.0 - decayProgress)
        } else {
            // Sustain
            return sustain
        }
    }
}
