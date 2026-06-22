import Foundation

/// Represents a type of white noise that can be generated.
public enum NoiseType: String, CaseIterable, Identifiable {

    /// White noise: equal energy per frequency.
    case white

    /// Pink noise: equal energy per octave.
    case pink

    /// Brown noise: energy decreases with frequency squared.
    case brown

    /// The unique identifier for this noise type (matches the raw value).
    public var id: String { rawValue }

    /// Human-readable display name.
    public var displayName: String {
        switch self {
        case .white:
            return "White Noise"
        case .pink:
            return "Pink Noise"
        case .brown:
            return "Brown Noise"
        }
    }

    /// A brief description for accessibility.
    public var description: String {
        switch self {
        case .white:
            return "Flat spectral density across all frequencies."
        case .pink:
            return "Power density decreases by 3 dB per octave."
        case .brown:
            return "Power density decreases by 6 dB per octave."
        }
    }
}
