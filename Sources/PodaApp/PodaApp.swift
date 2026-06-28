import SwiftUI

@main
struct PodaApp: App {
    var body: some Scene {
        MenuBarExtra {
            PomodoroView()
        } label: {
            Image(systemName: "timer")
        }
        .menuBarExtraStyle(.window)
    }
}
