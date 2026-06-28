import SwiftUI

/// Keyboard shortcut definitions for Poda actions.
struct KeyboardShortcut {
    let key: String
    let modifierFlags: ModifierFlags

    struct ModifierFlags: OptionSet {
        let rawValue: Int
        static let command = ModifierFlags(rawValue: 1 << 0)
        static let option = ModifierFlags(rawValue: 1 << 1)
        static let shift = ModifierFlags(rawValue: 1 << 2)
        static let control = ModifierFlags(rawValue: 1 << 3)
    }

    var name: String {
        var parts: [String] = []
        if modifierFlags.contains(.command) { parts.append("⌘") }
        if modifierFlags.contains(.option) { parts.append("⌥") }
        if modifierFlags.contains(.shift) { parts.append("⇧") }
        if modifierFlags.contains(.control) { parts.append("⌃") }
        return parts.joined(separator: "+") + (parts.isEmpty ? "" : " ") + key
    }
}

/// Global keyboard shortcuts.
struct GlobalShortcuts {
    static let togglePomodoro = KeyboardShortcut(key: " ", modifierFlags: [.command])
    static let togglePanel = KeyboardShortcut(key: "p", modifierFlags: [.command, .shift])
    static let skipPhase = KeyboardShortcut(key: "s", modifierFlags: [.command])
}

/// Local keyboard shortcuts within the app UI.
struct LocalShortcuts {
    static let startTimer = KeyboardShortcut(key: "return", modifierFlags: [])
    static let pauseTimer = KeyboardShortcut(key: "p", modifierFlags: [])
    static let quitApp = KeyboardShortcut(key: "q", modifierFlags: [.command])
}
