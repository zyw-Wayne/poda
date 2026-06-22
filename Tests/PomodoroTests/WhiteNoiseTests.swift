import XCTest
@testable import Poda

final class WhiteNoiseTests: XCTestCase {

    func testEnvelopeGainDuringAttack() {
        let env = Envelope(attack: 1.0, decay: 0.1, sustain: 1.0, release: 0.5)
        XCTAssertEqual(env.gain(at: 0.0), 0.0)
        XCTAssertEqual(env.gain(at: 0.5), 0.5)
        XCTAssertEqual(env.gain(at: 1.0), 1.0)
    }

    func testEnvelopeGainDuringDecay() {
        let env = Envelope(attack: 0.2, decay: 0.8, sustain: 0.6, release: 0.5)
        let gainAtDecayEnd = env.gain(at: 1.0) // attack + decay
        XCTAssertEqual(gainAtDecayEnd, 0.6, accuracy: 0.01)
    }

    func testEnvelopeGainInSustain() {
        let env = Envelope(attack: 0.2, decay: 0.1, sustain: 0.8, release: 0.5)
        XCTAssertEqual(env.gain(at: 5.0), 0.8)
    }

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
}
