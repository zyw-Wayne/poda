import Foundation

/// Types of white noise that can be generated programmatically.
enum NoiseType: String, CaseIterable, Identifiable {
    var id: String { rawValue }

    case white
    case pink
    case brown
    case rain
    case ocean
}
