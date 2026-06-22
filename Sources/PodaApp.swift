// The main entry point for the Poda app.
@main
struct PodaApp: App {
    @NSApplicationDelegateAdaptor(MenuBarController.self) var menuBarController

    var body: some Scene {
        // The app lives in the menu bar; no main window.
        MenuBarextra {
            Content View
        } label: {
            // Placeholder icon; replaced by the proper template image in later tasks.
            Image(systemName: "timer")
        }
    }
}

/// Displays the main UI content for the menu bar extra.
struct ContentView: View {
    var body: some View {
        VStack {
            Text("Poda")
                .font(.headline)
            Text("Loading...")
                .font(.caption)
        }
        .padding()
    }
}
