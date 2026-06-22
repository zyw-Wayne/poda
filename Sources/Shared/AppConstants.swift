import Foundation

/// Constants shared across the entire Poda application.
enum AppConstants {

    // MARK: - Identity

    /// The bundle identifier for Poda.
    static let bundleIdentifier = "com.zyw-wayne.poda"

    /// The display name of the application.
    static let appName = "Poda"

    // MARK: - Pomodoro Defaults

    /// Default duration of a work session in seconds (25 minutes).
    static let defaultWorkDuration: TimeInterval = 25 * 60

    /// Default duration of a short break in seconds (5 minutes).
    static let defaultShortBreakDuration: TimeInterval = 5 * 60

    /// Default duration of a long break in seconds (15 minutes).
    static let defaultLongBreakDuration: TimeInterval = 15 * 60

    /// Number of work sessions before a long break.
    static let sessionsBeforeLongBreak = 4

    // MARK: - UserDefaults Keys

    /// Key for storing the current locale identifier.
    static let localeKey = "com.zyw-wayne.poda.locale"

    /// Key for storing the preferred noise type identifier.
    static let noiseTypeKey = "com.zyw-wayne.poda.noiseType"

    /// Key for storing the user-chosen work duration.
    static let workDurationKey = "com.zyw-wayne.poda.workDuration"

    /// Key for storing the user-chosen short break duration.
    static let shortBreakDurationKey = "com.zyw-wayne.poda.shortBreakDuration"

    /// Key for storing the user-chosen long break duration.
    static let longBreakDurationKey = "com.zyw-wayne.poda.longBreakDuration"

    // MARK: - Notification Identifiers

    /// User-defined notification identifier for pomodoro session start.
    static let sessionStartNotificationIdentifier = "com.zyw-wayne.poda.notification.sessionStart"

    /// User-defined notification identifier for pomodoro session end.
    static let sessionEndNotificationIdentifier = "com.zyw-wayne.poda.notification.sessionEnd"
}
