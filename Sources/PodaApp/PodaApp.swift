import SwiftUI
import AppKit

@main
struct PodaApp: App {
    @ObservedObject private var engine = PomodoroEngine.shared

    init() {
        // Required for notifications on LSUIElement apps (macOS 14+)
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            PomodoroView()
        } label: {
            if engine.state == .running || engine.state == .paused {
                Text(compactTime)
                    .font(.system(size: 10, design: .monospaced))
                    .monospacedDigit()
            } else {
                Image(systemName: "timer")
            }
        }
        .menuBarExtraStyle(.window)
    }

    private var compactTime: String {
        let total = Int(engine.remainingTime)
        let m = total / 60
        let s = total % 60
        return String(format: "%02d:%02d", m, s)
    }
}
