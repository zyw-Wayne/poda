import XCTest
@testable import Poda

/// Deterministic clock for driving the engine without a real timer.
private final class FakeClock {
    var time: TimeInterval = 1_000
    func advance(_ seconds: TimeInterval) { time += seconds }
}

final class PomodoroEngineTests: XCTestCase {

    /// Creates an engine with phase-completion side effects (notification,
    /// completion sound) disabled — they require a host bundle and would crash
    /// the bundle-less SwiftPM test process. The real timer is disabled too so
    /// tests drive `tick()` through an injected clock.
    private func makeEngine(clock: FakeClock? = nil) -> PomodoroEngine {
        let engine = PomodoroEngine()
        engine.isSideEffectsEnabled = false
        engine.isTimerEnabled = false
        if let clock {
            engine.now = { clock.time }
        }
        return engine
    }

    /// Runs the current phase down to zero, then lets the engine transition.
    private func finishPhase(_ engine: PomodoroEngine, clock: FakeClock) {
        clock.advance(engine.phaseDuration)
        engine.tick()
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

    // MARK: - skip 语义

    func testSkipAdvancesToNextPhase() {
        let engine = makeEngine()
        engine.start()
        XCTAssertTrue(engine.currentPhase == .work)
        engine.skip()
        XCTAssertTrue(engine.currentPhase == .shortBreak || engine.currentPhase == .longBreak)
    }

    /// Skipping is an early exit, not a completion: it must not credit the
    /// phase in the counters, the cumulative time, or the notification path.
    func testSkipDoesNotCountAsCompleted() {
        let engine = makeEngine()
        engine.start()
        engine.skip()

        XCTAssertEqual(engine.cycleCount, 0)
        XCTAssertEqual(engine.completedInCycle, 0)
        XCTAssertEqual(engine.totalFocusTime, 0)
        XCTAssertEqual(engine.currentPhase, .shortBreak)
    }

    func testSkippedWorkPhaseNeverStartsALongBreak() {
        let engine = makeEngine()
        let cycles = engine.cyclesPerLongBreak
        engine.start()
        // Skip `cycles` work phases: none of them completed, so no long break.
        for _ in 0..<(cycles * 2) {
            engine.skip()
            XCTAssertNotEqual(engine.currentPhase, .longBreak)
        }
    }

    // MARK: - 自然完成

    func testNaturalWorkCompletionCountsOnce() {
        let clock = FakeClock()
        let engine = makeEngine(clock: clock)
        engine.start()
        let duration = engine.phaseDuration

        finishPhase(engine, clock: clock)

        XCTAssertEqual(engine.cycleCount, 1)
        XCTAssertEqual(engine.completedInCycle, 1)
        XCTAssertEqual(engine.totalFocusTime, duration, accuracy: 0.001)
        XCTAssertEqual(engine.currentPhase, .shortBreak)
    }

    func testLongBreakFollowsLastCompletedWorkPhase() {
        let clock = FakeClock()
        let engine = makeEngine(clock: clock)
        let cycles = engine.cyclesPerLongBreak
        engine.start()

        for completed in 1...cycles {
            finishPhase(engine, clock: clock)   // work -> break
            if completed < cycles {
                XCTAssertEqual(engine.currentPhase, .shortBreak)
                finishPhase(engine, clock: clock)   // shortBreak -> work
            }
        }

        XCTAssertEqual(engine.currentPhase, .longBreak)
        XCTAssertEqual(engine.completedInCycle, cycles)
    }

    /// The dials are per-cycle: they must reset when the long break ends,
    /// otherwise they stay fully lit from the 5th cycle onwards.
    func testCycleProgressResetsAfterLongBreak() {
        let clock = FakeClock()
        let engine = makeEngine(clock: clock)
        let cycles = engine.cyclesPerLongBreak
        engine.start()

        for _ in 0..<cycles {
            finishPhase(engine, clock: clock)   // work -> short/long break
            finishPhase(engine, clock: clock)   // break -> work
        }

        XCTAssertEqual(engine.currentPhase, .work)
        XCTAssertEqual(engine.completedInCycle, 0)
        XCTAssertEqual(engine.cycleCount, cycles)   // lifetime count keeps growing
    }

    func testResetClearsAllCounters() {
        let clock = FakeClock()
        let engine = makeEngine(clock: clock)
        engine.start()
        finishPhase(engine, clock: clock)

        engine.reset()

        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.currentPhase, .work)
        XCTAssertEqual(engine.cycleCount, 0)
        XCTAssertEqual(engine.completedInCycle, 0)
        XCTAssertEqual(engine.totalFocusTime, 0)
        XCTAssertEqual(engine.remainingTime, engine.phaseDuration, accuracy: 0.001)
    }

    // MARK: - 设置校验与快照

    func testCyclesBeforeLongBreakIsClamped() {
        let settings = PomodoroSettings.shared
        let original = settings.cyclesBeforeLongBreak
        defer { settings.cyclesBeforeLongBreak = original }

        settings.cyclesBeforeLongBreak = 0
        XCTAssertEqual(settings.safeCyclesBeforeLongBreak, 1)

        settings.cyclesBeforeLongBreak = -3
        XCTAssertEqual(settings.safeCyclesBeforeLongBreak, 1)

        settings.cyclesBeforeLongBreak = 7
        XCTAssertEqual(settings.safeCyclesBeforeLongBreak, 7)
    }

    /// Editing the duration while a phase runs must not rescale the ring or
    /// inflate the time credited when the phase ends.
    func testChangingDurationMidPhaseKeepsTheRunningSnapshot() {
        let clock = FakeClock()
        let engine = makeEngine(clock: clock)
        let settings = PomodoroSettings.shared
        let originalMinutes = settings.workMinutes
        defer { settings.workMinutes = originalMinutes }

        engine.start()
        let snapshot = engine.phaseDuration

        clock.advance(snapshot / 2)
        engine.tick()
        settings.workMinutes = originalMinutes + 30
        engine.tick()

        XCTAssertEqual(engine.phaseDuration, snapshot, accuracy: 0.001)
        XCTAssertEqual(engine.remainingTime, snapshot / 2, accuracy: 1)

        clock.advance(snapshot / 2)
        engine.tick()

        XCTAssertEqual(engine.totalFocusTime, snapshot, accuracy: 0.001)
    }

    /// The countdown is published once per whole second, so the view is not
    /// rebuilt at the timer's polling rate.
    func testRemainingTimeOnlyChangesOnWholeSeconds() {
        let clock = FakeClock()
        let engine = makeEngine(clock: clock)
        engine.start()
        let start = engine.remainingTime

        clock.advance(0.4)
        engine.tick()
        XCTAssertEqual(engine.remainingTime, start)

        clock.advance(0.7)
        engine.tick()
        XCTAssertEqual(engine.remainingTime, start - 1)
    }
}
