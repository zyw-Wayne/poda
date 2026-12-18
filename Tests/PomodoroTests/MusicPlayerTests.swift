import AVFoundation
import XCTest
@testable import Poda

final class MusicPlayerTests: XCTestCase {

    /// Absolute paths so the test does not depend on the working directory.
    private static let packageRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // PomodoroTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()   // package root

    /// A real, decodable file shipped with the app.
    private var playableTrack: URL {
        Self.packageRoot.appendingPathComponent("Sources/Resources/Sounds/forest.aac")
    }

    /// A path that does not exist, so AVAudioPlayer refuses to open it.
    private var missingTrack: URL {
        Self.packageRoot.appendingPathComponent(".build/poda-tests-missing.mp3")
    }

    private func open(_ url: URL) -> AVAudioPlayer? {
        try? AVAudioPlayer(contentsOf: url)
    }

    // MARK: - 有界重试（防止全目录不可解码时无限递归）

    func testFirstPlayableTrackKeepsTheCurrentTrackWhenItOpens() throws {
        let songs = [playableTrack, missingTrack]
        let opened = MusicPlayer.firstPlayableTrack(in: songs, startingAt: 0, open: open)
        XCTAssertEqual(try XCTUnwrap(opened).index, 0)
    }

    func testFirstPlayableTrackSkipsTracksThatFailToOpen() throws {
        let songs = [missingTrack, playableTrack]
        let opened = MusicPlayer.firstPlayableTrack(in: songs, startingAt: 0, open: open)
        XCTAssertEqual(try XCTUnwrap(opened).index, 1)
    }

    /// The original crash: every track failed to open and the skip advanced
    /// with `% count` forever. One full sweep must be enough to give up.
    func testFirstPlayableTrackReturnsNilWhenEveryTrackFails() {
        let songs = [missingTrack, missingTrack, missingTrack]
        var openAttempts = 0
        let opened = MusicPlayer.firstPlayableTrack(in: songs, startingAt: 0) { url in
            openAttempts += 1
            return open(url)
        }

        XCTAssertNil(opened)
        XCTAssertEqual(openAttempts, songs.count, "each track must be tried exactly once")
    }

    func testFirstPlayableTrackReturnsNilForAnEmptyList() {
        XCTAssertNil(MusicPlayer.firstPlayableTrack(in: [], startingAt: 0, open: open))
    }

    func testFirstPlayableTrackWrapsPastTheEnd() throws {
        let songs = [playableTrack, missingTrack, missingTrack]
        let opened = MusicPlayer.firstPlayableTrack(in: songs, startingAt: 2, open: open)
        XCTAssertEqual(try XCTUnwrap(opened).index, 0)
    }

    // MARK: - 音源过滤

    /// AVFoundation cannot decode these; advertising them made the player try
    /// files it could never open.
    func testUndecodableExtensionsAreNotAdvertised() {
        XCTAssertFalse(MusicPlayer.supportedExtensions.contains("ogg"))
        XCTAssertFalse(MusicPlayer.supportedExtensions.contains("wma"))
    }

    func testCommonFormatsAreAdvertised() {
        for ext in ["mp3", "m4a", "aac", "wav", "flac"] {
            XCTAssertTrue(MusicPlayer.supportedExtensions.contains(ext), "\(ext) should be supported")
        }
    }
}
