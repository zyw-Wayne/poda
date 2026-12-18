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
        /// Hovered surface.
        static let surfaceActive = Color.primary.opacity(0.08)
        /// Inactive track for the progress ring and cycle dots.
        static let track = Color.primary.opacity(0.10)
        static let inactiveDot = Color.primary.opacity(0.18)
    }

    enum Metrics {
        static let panelWidth: CGFloat = 264
        /// Tall enough for the settings page, so switching pages never resizes
        /// the window or moves the bottom bar.
        static let panelMinHeight: CGFloat = 411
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

/// Circular control used by the transport buttons. A non-nil `fill` is the
/// primary (phase-tinted) style; nil uses the neutral surface.
struct PodaCircleButtonStyle: ButtonStyle {
    let size: CGFloat
    var fill: Color?

    func makeBody(configuration: Configuration) -> some View {
        StyleBody(configuration: configuration, size: size, fill: fill)
    }

    private struct StyleBody: View {
        let configuration: ButtonStyleConfiguration
        let size: CGFloat
        let fill: Color?
        @State private var hovering = false

        var body: some View {
            configuration.label
                .frame(width: size, height: size)
                .background(backgroundColor, in: Circle())
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .onHover { hovering = $0 }
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
        }

        private var backgroundColor: Color {
            if let fill {
                return hovering ? fill.opacity(0.88) : fill
            }
            return hovering ? PodaTheme.Palette.surfaceActive : PodaTheme.Palette.surface
        }
    }
}

/// Rounded icon control for noise and track buttons. `selectedTint` keeps the
/// selected fill stable and suppresses the hover highlight.
struct PodaIconButtonStyle: ButtonStyle {
    let width: CGFloat
    let height: CGFloat
    var cornerRadius: CGFloat = 8
    var selectedTint: Color?

    func makeBody(configuration: Configuration) -> some View {
        StyleBody(configuration: configuration,
             width: width,
             height: height,
             cornerRadius: cornerRadius,
             selectedTint: selectedTint)
    }

    private struct StyleBody: View {
        let configuration: ButtonStyleConfiguration
        let width: CGFloat
        let height: CGFloat
        let cornerRadius: CGFloat
        let selectedTint: Color?
        @State private var hovering = false

        var body: some View {
            configuration.label
                .frame(width: width, height: height)
                .background(
                    backgroundColor,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .onHover { hovering = $0 }
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
        }

        private var backgroundColor: Color {
            if let selectedTint { return selectedTint.opacity(0.12) }
            return hovering ? PodaTheme.Palette.surfaceActive : .clear
        }
    }
}

/// Text action used by the bottom bar. No hover fill: over the menu bar
/// material a translucent capsule picks up the desktop colour and reads as a
/// coloured blob, so feedback is limited to press scale/opacity.
struct PodaTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        StyleBody(configuration: configuration)
    }

    private struct StyleBody: View {
        let configuration: ButtonStyleConfiguration

        var body: some View {
            configuration.label
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .opacity(configuration.isPressed ? 0.7 : 1)
                .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
        }
    }
}
