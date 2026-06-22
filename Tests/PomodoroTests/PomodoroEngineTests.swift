import Foundation
import XCTest
@testable import Poda

/// Tests for ``PomodoroEngine`` state transitions and countdown behavior.
final class PomodoroEngineTests: XCTestCase {

    /// Verifies that a new engine starts in the inactive state.
    func testInitialStateIsInactive() {
        let engine = PomodoroEngine()
        XCTAssertEqual(engine.sessionState, .inactive)
        XCTAssertEqual(engine.completedSessions, 0)
    }

    /// Verifies that starting a session transitions to working state.
    func testStartSessionTransitionsToWorking() {
        let engine = PomodoroEngine()
        XCTAssertNoThrow(try engine.startSession())
        XCTAssertEqual(engine.sessionState, .working)
        XCTAssertTrue(engine.sessionState.isActive)
    }

    /// Verifies that starting while already running throws an error.
    func testStartWhileRunningThrowsError() {
        let engine = PomodoroEngine()
        XCTAssertNoThrow(try engine.startSession())
        XCTAssertThrowsError(try engine.startSession()) { error in
            XCTAssert(error is PomodoroError)
        }
    }

    /// Verifies that stopping an inactive session throws an error.
    func testStopWhileInactiveThrowsError() {
        let engine = PomodoroEngine()
        XCTAssertThrowsError(try engine.stopSession()) { error in
            guard case .notRunning = error as! PomodoroError else {
                XCTFail("Expected .notRunning error")
                return
            }
        }
    }

    /// Verifies that resetting returns the engine to defaults.
    func testResetReturnsToDefaults() {
        let engine = PomodoroEngine()
        XCTAssertNoThrow(try engine.startSession())
        engine.reset()
        XCTAssertEqual(engine.sessionState, .inactive)
        XCTAssertEqual(engine.completedSessions, 0)
    }
}
