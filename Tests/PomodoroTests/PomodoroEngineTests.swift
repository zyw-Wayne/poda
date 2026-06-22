import XCTest
@testable import Poda

final class PomodoroEngineTests: XCTestCase {

    func testInitialStateIsIdle() {
        let engine = PomodoroEngine()
        XCTAssertEqual(engine.state, .idle)
    }

    func testStartChangesStateToRunning() {
        let engine = PomodoroEngine()
        engine.start()
        XCTAssertEqual(engine.state, .running)
    }

    func testPauseChangesStateToPaused() {
        let engine = PomodoroEngine()
        engine.start()
        engine.pause()
        XCTAssertEqual(engine.state, .paused)
    }

    func testResumeContinuesFromPaused() {
        let engine = PomodoroEngine()
        engine.start()
        engine.pause()
        engine.resume()
        XCTAssertEqual(engine.state, .running)
    }

    func testSkipAdvancesToNextPhase() {
        let engine = PomodoroEngine()
        engine.start()
        XCTAssertTrue(engine.currentPhase == .work)
        engine.skip()
        XCTAssertTrue(engine.currentPhase == .shortBreak || engine.currentPhase == .longBreak)
    }

    func testCycleCountIncrementsOnWorkCompletion() {
        let engine = PomodoroEngine()
        engine.start()
        // Simulate work completion by advancing time
        let duration = AppConstants.Pomodoro.cyclesBeforeLongBreak
        for _ in 0..<duration {
            engine.completePhase()
        }
        XCTAssertEqual(engine.cycleCount, duration)
    }

    func testLongBreakAfterFourCycles() {
        let engine = PomodoroEngine()
        engine.start()
        XCTAssertTrue(engine.currentPhase == .work)

        // Complete 4 work cycles
        for _ in 0..<4 {
            engine.completePhase() // work -> shortBreak
            engine.completePhase() // shortBreak -> work
        }

        // 5th work completion should trigger long break
        engine.completePhase() // work -> longBreak
        XCTAssertEqual(engine.currentPhase, .longBreak)
    }
}
