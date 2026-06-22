import Cocoa
import SwiftUI

/// Controls the menu bar extra and its associated popup menu.
public final class MenuBarController: NSObject, NSApplicationDelegate {

    /// The system menu bar extra owned by this controller.
    private var menuBarExtra: NSMenuExtra?

    /// The menu displayed when the user clicks the menu bar icon.
    private var popupMenu: NSMenu

    /// Initializes a new menu bar controller and builds the default popup menu.
    public override init() {
        popupMenu = NSMenu()
        popupMenu.title = AppConstants.appName

        super.init()

        configureMainMenu()
    }

    // MARK: - Configuration

    /// Configures the top-level menu items shown in the menu bar popup.
    private func configureMainMenu() {
        let startItem = NSMenuItem(
            title: LocalizationManager.shared.localize(key: "menu.start"),
            action: #selector(startPomodoro),
            keyEquivalent: ""
        )
        startItem.toolTip = "Start the next pomodoro session."
        popupMenu.addItem(startItem)

        let stopItem = NSMenuItem(
            title: LocalizationManager.shared.localize(key: "menu.stop"),
            action: #selector(stopPomodoro),
            keyEquivalent: ""
        )
        stopItem.toolTip = "Stop the current pomodoro session."
        popupMenu.addItem(stopItem)

        popupMenu.addItem(NSMenuItem.separator())

        let settingsItem = NSMenuItem(
            title: LocalizationManager.shared.localize(key: "menu.settings"),
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        popupMenu.addItem(settingsItem)

        popupMenu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(
            title: LocalizationManager.shared.localize(key: "menu.quit"),
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.toolTip = "Quit Poda."
        popupMenu.addItem(quitItem)
    }

    // MARK: - Actions

    /// Starts the pomodoro timer when invoked from the menu.
    @objc private func startPomodoro() {
        // Stub: will connect to PomodoroEngine in a later task.
    }

    /// Stops the current pomodoro session when invoked from the menu.
    @objc private func stopPomodoro() {
        // Stub: will connect to PomodoroEngine in a later task.
    }

    /// Opens the settings interface when invoked from the menu.
    @objc private func openSettings() {
        // Stub: will present a settings window in a later task.
    }

    /// Quits the application when invoked from the menu.
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
