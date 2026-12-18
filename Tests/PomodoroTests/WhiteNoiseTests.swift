import XCTest
@testable import Poda

final class WhiteNoiseTests: XCTestCase {

    func testNoiseTypeHasUniqueIds() {
        let types = NoiseType.allCases
        let ids = types.map { $0.id }
        XCTAssertEqual(ids.count, Set(ids).count)
    }

    func testNoiseTypeDisplayNameIsNonEmpty() {
        for type in NoiseType.allCases {
            XCTAssertFalse(type.displayName.isEmpty, "displayName for \(type) should not be empty")
        }
    }

    /// Each case must map to a distinct bundled sound; a duplicate file name
    /// would make two buttons play the same audio.
    func testEveryNoiseTypeHasADistinctSoundFile() {
        let names = NoiseType.allCases.map(\.fileName)
        XCTAssertEqual(names.count, Set(names).count)
    }
}
