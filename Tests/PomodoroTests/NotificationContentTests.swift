import XCTest
@testable import Poda

final class NotificationContentTests: XCTestCase {

    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    private let now = Date(timeIntervalSince1970: 10_000)   // 02:46 UTC

    /// A long break used to be announced with the short-break length, so the
    /// notification claimed "休息 5 分钟" for a 15-minute break.
    func testLongBreakIsAnnouncedWithItsOwnDuration() {
        let settings = PomodoroSettings.shared
        let content = NotificationManager.completionContent(
            for: .work,
            nextPhase: .longBreak,
            cycleCount: 4,
            totalCycles: 4,
            totalFocus: settings.workDuration * 4,
            totalBreak: 0,
            now: now,
            formatter: formatter
        )

        XCTAssertTrue(content.subtitle.hasPrefix("休息 \(settings.longBreakMinutes) 分钟"),
                      "got: \(content.subtitle)")
        XCTAssertEqual(content.title, "🍅 专注完成")
    }

    func testShortBreakIsAnnouncedWithItsOwnDuration() {
        let settings = PomodoroSettings.shared
        let content = NotificationManager.completionContent(
            for: .work,
            nextPhase: .shortBreak,
            cycleCount: 1,
            totalCycles: 4,
            totalFocus: settings.workDuration,
            totalBreak: 0,
            now: now,
            formatter: formatter
        )

        XCTAssertTrue(content.subtitle.hasPrefix("休息 \(settings.shortBreakMinutes) 分钟"),
                      "got: \(content.subtitle)")
    }

    func testBreakCompletionAnnouncesTheNextWorkPhase() {
        let settings = PomodoroSettings.shared
        let content = NotificationManager.completionContent(
            for: .shortBreak,
            nextPhase: .work,
            cycleCount: 1,
            totalCycles: 4,
            totalFocus: settings.workDuration,
            totalBreak: settings.shortBreakDuration,
            now: now,
            formatter: formatter
        )

        XCTAssertTrue(content.subtitle.hasPrefix("专注 \(settings.workMinutes) 分钟"),
                      "got: \(content.subtitle)")
        XCTAssertTrue(content.body.hasPrefix("第 2/4 轮"), "got: \(content.body)")
    }

    func testLongBreakCompletionReportsTheFinishedCycle() {
        let content = NotificationManager.completionContent(
            for: .longBreak,
            nextPhase: .work,
            cycleCount: 4,
            totalCycles: 4,
            totalFocus: 0,
            totalBreak: 0,
            now: now,
            formatter: formatter
        )

        XCTAssertTrue(content.body.hasPrefix("已完成 4 轮"), "got: \(content.body)")
        XCTAssertEqual(content.title, "🌊 长休息结束")
    }
}
