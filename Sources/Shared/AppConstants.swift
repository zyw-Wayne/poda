import Foundation

/// Centralized app constants. Changing a value here must propagate to all consumers.
enum AppConstants {

    /// Bundle identifier used for UserDefaults and App Support paths.
    static let bundleIdentifier = "com.zyw-wayne.poda"

    /// Application Support directory: ~/Library/Application Support/com.zyw-wayne.poda
    static let appSupportDirectory: URL = {
        let urls = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        return urls[0].appendingPathComponent(bundleIdentifier, isDirectory: true)
    }()

    /// Default pomodoro durations in seconds.
    enum Pomodoro {
        static let workDuration: TimeInterval = 25 * 60
        static let shortBreakDuration: TimeInterval = 5 * 60
        static let longBreakDuration: TimeInterval = 15 * 60
        static let cyclesBeforeLongBreak = 4
    }
}
