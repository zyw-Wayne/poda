import Foundation
import XCTest
@testable import Poda

/// Tests for ``NoiseType`` properties and conformance.
final class NoiseTypeTests: XCTestCase {

    /// Verifies that all noise types are identifiable and have display names.
    func testAllNoiseTypesHaveDisplayName() {
        for type in NoiseType.allCases {
            XCTAssertFalse(type.displayName.isEmpty, "\(type) should have a display name.")
            XCTAssertFalse(type.description.isEmpty, "\(type) should have a description.")
            XCTAssertEqual(type.id, type.rawValue)
        }
    }

    /// Verifies that exactly three noise types exist.
    func testNoiseTypeCount() {
        XCTAssertEqual(NoiseType.allCases.count, 3)
    }

    /// Verifies raw values match expected strings.
    func testNoiseTypeRawValues() {
        XCTAssertEqual(NoiseType.white.rawValue, "white")
        XCTAssertEqual(NoiseType.pink.rawValue, "pink")
        XCTAssertEqual(NoiseType.brown.rawValue, "brown")
    }
}
