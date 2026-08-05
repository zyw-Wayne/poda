import XCTest
@testable import Poda

final class PomodoroEngineTests: XCTestCase {

    /// Creates an engine with phase-completion side effects (notification,
    /// completion sound) disabled — they require a host bundle and would crash
    /// the bundle-less SwiftPM test process.
    private func makeEngine() -> PomodoroEngine {
        let engine = PomodoroEngine()
        engine.isSideEffectsEnabled = false
        return engine
    }

    func testInitialStateIsIdle() {
        let engine = makeEngine()
        XCTAssertEqual(engine.state, .idle)
    }

    func testStartChangesStateToRunning() {
        let engine = makeEngine()
        engine.start()
        XCTAssertEqual(engine.state, .running)
    }

    func testPauseChangesStateToPaused() {
        let engine = makeEngine()
        engine.start()
        engine.pause()
        XCTAssertEqual(engine.state, .paused)
    }

    func testResumeContinuesFromPaused() {
        let engine = makeEngine()
        engine.start()
        engine.pause()
        engine.resume()
        XCTAssertEqual(engine.state, .running)
    }

    func testSkipAdvancesToNextPhase() {
        let engine = makeEngine()
        engine.start()
        XCTAssertTrue(engine.currentPhase == .work)
        engine.skip()
        XCTAssertTrue(engine.currentPhase == .shortBreak || engine.currentPhase == .longBreak)
    }

    func testCycleCountIncrementsOnWorkCompletion() {
        let engine = makeEngine()
        engine.start()
        // skip() advances exactly one phase: completing work (cycleCount += 1)
        // and its following break is two skips, so 4 work completions = 8 skips.
        for _ in 0..<4 {
            engine.skip() // work -> break phase (increments cycleCount)
            engine.skip() // break -> work
        }
        XCTAssertEqual(engine.cycleCount, AppConstants.Pomodoro.cyclesBeforeLongBreak)
    }

    func testLongBreakAfterFourCycles() {
        let engine = makeEngine()
        engine.start()
        XCTAssertTrue(engine.currentPhase == .work)

        // Complete 3 full cycles (work -> shortBreak -> work)
        for _ in 0..<3 {
            engine.skip() // work -> shortBreak
            engine.skip() // shortBreak -> work
        }

        // 4th work completion should trigger long break
        engine.skip() // work -> longBreak
        XCTAssertEqual(engine.currentPhase, .longBreak)
    }
}
