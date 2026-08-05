import Foundation

/// Types of ambient sounds.
enum NoiseType: String, CaseIterable, Identifiable {
    var id: String { rawValue }

    case forest
    case campfire
    case stream
    case thunderstorm
    case ocean

    /// User-facing display name.
    var displayName: String {
        switch self {
        case .forest:       return "森林"
        case .campfire:     return "篝火"
        case .stream:       return "溪流"
        case .thunderstorm: return "雷雨"
        case .ocean:        return "海浪"
        }
    }
}
