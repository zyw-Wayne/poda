import SwiftUI

/// Keyboard shortcut definitions for Poda actions.
struct KeyboardShortcut {
    let key: String
    let modifiers: Set<NSEvent.ModifierType>

    var name: String {
        let modifierNames = modifiers.map { modifierName($0) }.joined(separator: "+")
        return modifierNames + (modifierNames.isEmpty ? "" : " ") + key
    }

    private func modifierName(_ type: NSEvent.ModifierType) -> String {
        switch type {
        case .command: return "⌘"
        case .option: return "⌥"
        case .shift: return "⇧"
        case .control: return "⌃"
        @unknown default: return ""
        }
    }
}

/// Global keyboard shortcuts registered via System Preferences.
struct GlobalShortcuts {
    static let togglePomodoro = KeyboardShortcut(key: " ", modifiers: [.command])
    static let togglePanel = KeyboardShortcut(key: "p", modifiers: [.command, .shift])
    static let skipPhase = KeyboardShortcut(key: "s", modifiers: [.command])
}

/// Local keyboard shortcuts within the app UI.
struct LocalShortcuts {
    static let startTimer = KeyboardShortcut(key: "return", modifiers: [])
    static let pauseTimer = KeyboardShortcut(key: "p", modifiers: [])
    static let quitApp = KeyboardShortcut(key: "q", modifiers: [.command])
}
