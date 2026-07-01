import Foundation
import SwiftUI

/// Persisted pomodoro duration settings. Changes take effect immediately.
final class PomodoroSettings: ObservableObject {
    static let shared = PomodoroSettings()

    @AppStorage("workMinutes") var workMinutes: Int = 25 {
        didSet { objectWillChange.send() }
    }
    @AppStorage("shortBreakMinutes") var shortBreakMinutes: Int = 5 {
        didSet { objectWillChange.send() }
    }
    @AppStorage("longBreakMinutes") var longBreakMinutes: Int = 15 {
        didSet { objectWillChange.send() }
    }
    @AppStorage("cyclesBeforeLongBreak") var cyclesBeforeLongBreak: Int = 4 {
        didSet { objectWillChange.send() }
    }
    @AppStorage("stopAudioOnBreak") var stopAudioOnBreak: Bool = true {
        didSet { objectWillChange.send() }
    }

    var workDuration: TimeInterval { TimeInterval(workMinutes * 60) }
    var shortBreakDuration: TimeInterval { TimeInterval(shortBreakMinutes * 60) }
    var longBreakDuration: TimeInterval { TimeInterval(longBreakMinutes * 60) }

    private init() {}
}
