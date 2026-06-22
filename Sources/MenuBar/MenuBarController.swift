import SwiftUI
import AppKit

/// Manages the menu bar status item and its popup menu.
/// Singleton lifecycle managed by PodaApp.
final class MenuBarController: ObservableObject {
    static let shared = MenuBarController()

    @Published var isPanelVisible = false

    private var statusItem: NSStatusItem?
    private var panel: NSPanel?

    private init() {
        setupStatusBar()
    }

    // MARK: - Status Bar Setup

    /// Creates the menu bar status item with the timer system image.
    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.image = NSImage(systemSymbolName: "timer", accessibilityDescription: String(localized: "menu.pomodoro"))
        statusItem?.button?.action = #selector(togglePanel)
        statusItem?.button?.target = self
    }

    // MARK: - Panel Toggle

    /// Shows or hides the floating function panel.
    @objc func togglePanel() {
        if isPanelVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    /// Creates and displays the floating function panel.
    private func showPanel() {
        if panel == nil {
            panel = createPanel()
        }
        panel?.orderFront(nil)
        isPanelVisible = true
    }

    /// Hides the floating panel without destroying it (window reuse).
    private func hidePanel() {
        panel?.orderOut(nil)
        isPanelVisible = false
    }

    /// Creates a utility-style floating panel for the function tab.
    private func createPanel() -> NSPanel {
        let panel = NSPanel(
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: nil
        )
        panel.title = String(localized: "menu.pomodoro")
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces]
        panel.contentView = NSHostingView(rootView: PomodoroView())
        panel.setContentSize(NSSize(width: 320, height: 200))
        return panel
    }
}
