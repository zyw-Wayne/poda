import XCTest
@testable import Poda

final class NoisePlaybackStateTests: XCTestCase {

    func testStartingMarksPlaybackAndAllowsTheNextSchedule() {
        var state = NoisePlaybackState()
        state.start()

        XCTAssertTrue(state.isPlaying)
        XCTAssertTrue(state.shouldReschedule(from: state.generation))
    }

    /// Re-scheduling is driven by a completion handler that runs on the audio
    /// thread. Once stop() has run, the callback belonging to the previous
    /// playback must not restart the sound.
    func testStopInvalidatesPendingReschedules() {
        var state = NoisePlaybackState()
        state.start()
        let runningGeneration = state.generation

        state.stop()

        XCTAssertFalse(state.isPlaying)
        XCTAssertFalse(state.shouldReschedule(from: runningGeneration))
    }

    /// `stop()` used to `guard playerNode` before touching any state, so a
    /// failed engine setup left `isPlaying` stuck true forever.
    func testStopClearsPlaybackEvenWhenAlreadyStopped() {
        var state = NoisePlaybackState()
        state.stop()
        XCTAssertFalse(state.isPlaying)
        state.stop()
        XCTAssertFalse(state.isPlaying)
    }

    func testEveryStopAdvancesTheGeneration() {
        var state = NoisePlaybackState()
        let initial = state.generation
        state.stop()
        let afterFirst = state.generation
        state.stop()
        XCTAssertNotEqual(initial, afterFirst)
        XCTAssertNotEqual(afterFirst, state.generation)
    }
}
