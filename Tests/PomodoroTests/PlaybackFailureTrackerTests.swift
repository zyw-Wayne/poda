import XCTest
@testable import Poda

final class PlaybackFailureTrackerTests: XCTestCase {

    func testPlayingATrackToTheEndResetsTheCount() {
        var tracker = PlaybackFailureTracker(limit: 5)
        _ = tracker.recordFailure()
        _ = tracker.recordFailure()

        tracker.recordSuccess()

        XCTAssertEqual(tracker.count, 0)
    }

    func testBreakerTripsAtTheLimit() {
        var tracker = PlaybackFailureTracker(limit: 5)
        for _ in 0..<4 {
            XCTAssertFalse(tracker.recordFailure())
        }
        XCTAssertTrue(tracker.recordFailure(), "the fifth consecutive failure must stop playback")
    }

    func testSuccessBetweenFailuresPreventsTheBreaker() {
        var tracker = PlaybackFailureTracker(limit: 3)
        XCTAssertFalse(tracker.recordFailure())
        XCTAssertFalse(tracker.recordFailure())
        tracker.recordSuccess()
        XCTAssertFalse(tracker.recordFailure())
        XCTAssertFalse(tracker.recordFailure())
        XCTAssertTrue(tracker.recordFailure())
    }

    func testResetClearsTheCount() {
        var tracker = PlaybackFailureTracker(limit: 5)
        _ = tracker.recordFailure()
        tracker.reset()
        XCTAssertEqual(tracker.count, 0)
    }
}
