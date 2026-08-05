// ⚠️ 预留未接线：本文件定义的所有快捷键均未注册到任何监听器（无 NSEvent
// monitor、无 .keyboardShortcut modifier），当前不生效。
// 若要启用需注意：GlobalShortcuts.togglePomodoro 的 ⌘␣ 与 macOS Spotlight
// 冲突，全局热键还需要辅助功能权限——启用前应重新设计键位。
// 保留此文件以记录快捷键设计意图。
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
