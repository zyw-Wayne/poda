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
    /// 音乐音源：false = 本地音乐文件夹；true = 在线电台（随机 FM）。
    /// 切源动作（停播、清队列、清自动恢复）见 didSet，spec §5.3。
    @AppStorage("useOnlineSource") var useOnlineSource = false {
        didSet {
            objectWillChange.send()
            // 切源即停播并清理：防止 restoreAudio 在下次进入 work/resume 时
            // 隐式播放新音源（PomodoroEngine.swift restoreAudio 检查 savedMusicWasPlaying）
            MusicPlayer.shared.stop()
            MusicPlayer.shared.clearOnlineState()
            PomodoroEngine.shared.clearAudioRestoreState()
        }
    }

    var workDuration: TimeInterval { TimeInterval(workMinutes * 60) }
    var shortBreakDuration: TimeInterval { TimeInterval(shortBreakMinutes * 60) }
    var longBreakDuration: TimeInterval { TimeInterval(longBreakMinutes * 60) }

    /// `@AppStorage` accepts whatever is already in UserDefaults, so the raw
    /// value can be 0 or negative when edited outside the Stepper's range —
    /// `% 0` traps and `0..<n` crashes. Always read through this.
    var safeCyclesBeforeLongBreak: Int { max(1, cyclesBeforeLongBreak) }

    private init() {}
}
