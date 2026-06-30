import Foundation

/// Types of ambient sounds.
enum NoiseType: String, CaseIterable, Identifiable {
    var id: String { rawValue }

    case forest
    case campfire
    case stream
    case thunderstorm
    case ocean
}
