import AppKit
import SwiftUI

/// Visual constants for the menu bar panel. Kept in one place so the timer,
/// settings and audio surfaces share the same rhythm and accent colours.
enum PodaTheme {

    enum Palette {
        /// Work phase accent (tomato orange).
        static let work = Color(red: 0.949, green: 0.420, blue: 0.231)
        /// Break phase accent (calm green).
        static let rest = Color(red: 0.247, green: 0.682, blue: 0.478)
        /// Raised surface on top of the menu bar material.
        static let surface = Color.primary.opacity(0.045)
        /// Inactive track for the progress ring and cycle dots.
        static let track = Color.primary.opacity(0.10)
        static let inactiveDot = Color.primary.opacity(0.18)
    }

    enum Metrics {
        static let panelWidth: CGFloat = 264
        static let panelPadding: CGFloat = 14
        static let ringSize: CGFloat = 112
        static let ringStroke: CGFloat = 7
        static let primaryButton: CGFloat = 44
        static let secondaryButton: CGFloat = 30
        static let cardRadius: CGFloat = 10
        static let noiseButtonWidth: CGFloat = 36
        static let noiseButtonHeight: CGFloat = 32
        static let sectionSpacing: CGFloat = 14
        static let controlSpacing: CGFloat = 20
    }

    enum Typography {
        static let timer = Font.system(size: 30, weight: .semibold, design: .rounded)
            .monospacedDigit()
        static let phase = Font.system(size: 11, weight: .medium)
        static let body = Font.system(size: 12)
        static let micro = Font.system(size: 10)
        static let sectionTitle = Font.system(size: 10, weight: .semibold)
    }

    static func accent(for phase: PomodoroPhase) -> Color {
        switch phase {
        case .work: return Palette.work
        case .shortBreak, .longBreak: return Palette.rest
        }
    }
}

extension View {
    /// Raised card used by the audio controls and settings groups.
    func podaCard() -> some View {
        self
            .padding(10)
            .background(
                PodaTheme.Palette.surface,
                in: RoundedRectangle(cornerRadius: PodaTheme.Metrics.cardRadius, style: .continuous)
            )
    }
}

/// App icon loaded from the bundle copied by `build-and-run.sh`.
/// The asset catalog is not shipped in the app bundle, so `Image("icon")`
/// cannot resolve there; `icon.icns` is the reliable resource.
struct PodaAppIcon: View {
    let size: CGFloat

    var body: some View {
        Group {
            if let image = Self.image {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Image(systemName: "timer")
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.18)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static let image: NSImage? = {
        for ext in ["icns", "png"] {
            if let url = Bundle.main.url(forResource: "icon", withExtension: ext),
               let image = NSImage(contentsOf: url) {
                return image
            }
        }
        return nil
    }()
}
