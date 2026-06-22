import Foundation

/// Types of white noise that can be generated programmatically.
enum NoiseType: String, CaseIterable, Identifiable {
    var id: String { rawValue }

    case white
    case pink
    case brown
    case rain
    case ocean

    /// Human-readable label for display in UI.
    var displayName: String {
        switch self {
        case .white:
            return String(localized: "noise.white")
        case .pink:
            return String(localized: "noise.pink")
        case .brown:
            return String(localized: "noise.brown")
        case .rain:
            return String(localized: "noise.rain")
        case .ocean:
            return String(localized: "noise.ocean")
        }
    }
}
