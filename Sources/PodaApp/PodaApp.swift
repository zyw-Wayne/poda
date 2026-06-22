import SwiftUI

@main
struct PodaApp: App {
    let menuBarController: MenuBarController

    init() {
        menuBarController = MenuBarController()
        NotificationManager.shared.requestPermission()
    }

    var body: some Scene {
        MenuBarExtra {
            NavigationStack {
                Text(String(localized: "menu.settings"))
                    .navigationTitle(String(localized: "menu.settings"))
            }
        } label: {
            Image(systemName: "timer")
        }
    }
}
