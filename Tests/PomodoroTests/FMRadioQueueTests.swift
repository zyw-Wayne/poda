import XCTest
@testable import Poda

final class FMRadioQueueTests: XCTestCase {

    private func makeSong(songId: Int) -> FMSong {
        FMSong(title: "Song \(songId)", artist: "Artist \(songId)",
               src: "https://cdn.example.com/\(songId).mp3")
    }

    private func makeSong(songId: Int, src: String?) -> FMSong {
        FMSong(title: "Song \(songId)", artist: "Artist \(songId)", src: src)
    }

    // MARK: - 播放与拉取

    func testPlayFetchesBatchWhenQueueIsEmpty() {
        let queue = FMRadioQueue()
        let songs = [makeSong(songId: 1), makeSong(songId: 2)]
        queue.fetch = { completion in completion(.success(songs)) }

        queue.play()

        XCTAssertEqual(queue.currentSong, songs[0])
        XCTAssertEqual(queue.queue.count, 2)
    }

    func testPlayDoesNotFetchWhenQueueHasSongs() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.success([self.makeSong(songId: 1)])) }
        queue.play()

        var fetchCount = 0
        queue.fetch = { completion in fetchCount += 1; completion(.success([self.makeSong(songId: 9)])) }
        queue.play()

        XCTAssertEqual(fetchCount, 0)
        XCTAssertEqual(queue.currentSong?.title, "Song 1")
    }

    func testSkipAdvancesToNextSong() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.success([self.makeSong(songId: 1), self.makeSong(songId: 2), self.makeSong(songId: 3)])) }
        queue.play()

        queue.skip()
        XCTAssertEqual(queue.currentSong?.title, "Song 2")
        queue.skip()
        XCTAssertEqual(queue.currentSong?.title, "Song 3")
    }

    func testSkipAtEndOfQueueTriggersRefill() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.success([self.makeSong(songId: 1)])) }
        queue.play()

        var fetchCount = 0
        queue.fetch = { completion in fetchCount += 1; completion(.success([self.makeSong(songId: 10)])) }
        queue.skip()

        XCTAssertEqual(fetchCount, 1)
        XCTAssertEqual(queue.currentSong?.title, "Song 10")
    }

    // MARK: - 过滤（单曲跳过）

    func testSongsWithMissingOrInvalidSourceAreFilteredOut() {
        let queue = FMRadioQueue()
        let missing = makeSong(songId: 1, src: nil)
        let ftp = makeSong(songId: 2, src: "ftp://cdn.example.com/2.mp3")
        let good = makeSong(songId: 3)
        queue.fetch = { completion in completion(.success([missing, ftp, good])) }

        queue.play()

        XCTAssertEqual(queue.queue, [good])
        XCTAssertEqual(queue.currentSong, good)
    }

    // MARK: - 失败与停止

    func testEmptyBatchCountsAsFailure() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.success([])) }

        queue.play()

        XCTAssertEqual(queue.consecutiveFailures, 1)
        XCTAssertFalse(queue.isStopped)
    }

    func testFetchFailureIncrementsFailureCount() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.failure(FMError.network)) }

        queue.play()

        XCTAssertEqual(queue.consecutiveFailures, 1)
        XCTAssertTrue(queue.queue.isEmpty)
        XCTAssertFalse(queue.isFetching)
    }

    func testFetchFailureNotifiesListener() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.failure(FMError.network)) }
        var failed = false
        queue.onFetchFailed = { failed = true }

        queue.play()

        XCTAssertTrue(failed)
    }

    func testEmptyBatchNotifiesListener() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.success([])) }
        var failed = false
        queue.onFetchFailed = { failed = true }

        queue.play()

        XCTAssertTrue(failed)
    }

    func testFiveConsecutiveFailuresStopPlayback() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.failure(FMError.network)) }
        var stopped = false
        queue.onPlaybackStopped = { stopped = true }

        for _ in 0..<5 { queue.play() }

        XCTAssertTrue(queue.isStopped)
        XCTAssertTrue(stopped)

        // 停止后 skip 不应触发拉取（保持停止）；play 才是手动重试
        var fetchCount = 0
        queue.fetch = { completion in fetchCount += 1; completion(.success([self.makeSong(songId: 9)])) }
        queue.skip()
        XCTAssertEqual(fetchCount, 0)
    }

    func testPlayAfterStopRetriesFetch() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.failure(FMError.network)) }
        for _ in 0..<5 { queue.play() }
        XCTAssertTrue(queue.isStopped)

        // 用户再次手动播放：解除停止并重新拉取
        queue.fetch = { completion in completion(.success([self.makeSong(songId: 1)])) }
        queue.play()

        XCTAssertFalse(queue.isStopped)
        XCTAssertEqual(queue.currentSong?.title, "Song 1")
    }

    func testSuccessResetsFailureCount() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.failure(FMError.network)) }
        queue.play()
        XCTAssertEqual(queue.consecutiveFailures, 1)

        queue.fetch = { completion in completion(.success([self.makeSong(songId: 1)])) }
        queue.play()

        XCTAssertEqual(queue.consecutiveFailures, 0)
        XCTAssertFalse(queue.isStopped)
    }

    // MARK: - FMSong 解码（API 契约，spec §9.2）

    func testFMSongDecodesFromAPIJSON() throws {
        let json = #"{"id":"1130_1","title":"Lähetkö landelle","artist":"Zepala","src":"https://cdn2.indie.cn/indie/song/1/2.mp3"}"#
        let song = try JSONDecoder().decode(FMSong.self, from: Data(json.utf8))
        XCTAssertEqual(song.title, "Lähetkö landelle")
        XCTAssertEqual(song.artist, "Zepala")
        XCTAssertEqual(song.src, "https://cdn2.indie.cn/indie/song/1/2.mp3")
    }

    func testFMSongDecodesMissingTitleAndArtist() throws {
        let json = #"{"id":"1130_1","src":"https://cdn2.indie.cn/indie/song/1/2.mp3"}"#
        let song = try JSONDecoder().decode(FMSong.self, from: Data(json.utf8))
        XCTAssertNil(song.title)
        XCTAssertNil(song.artist)
        XCTAssertEqual(song.src, "https://cdn2.indie.cn/indie/song/1/2.mp3")
    }

    func testFMSongDecodesMissingSourceAsNil() throws {
        let json = #"{"id":"1130_1","title":"x","artist":"y"}"#
        let song = try JSONDecoder().decode(FMSong.self, from: Data(json.utf8))
        XCTAssertNotNil(song)
        XCTAssertNil(song.src)
    }

    // MARK: - 清空与并发

    func testClearResetsQueueAndFailures() {
        let queue = FMRadioQueue()
        queue.fetch = { completion in completion(.failure(FMError.network)) }
        queue.play()

        queue.clear()

        XCTAssertTrue(queue.queue.isEmpty)
        XCTAssertEqual(queue.consecutiveFailures, 0)
        XCTAssertFalse(queue.isStopped)
        XCTAssertFalse(queue.isFetching)
    }

    func testStaleFetchResultAfterClearIsDiscarded() {
        let queue = FMRadioQueue()
        var capturedCompletion: ((Result<[FMSong], Error>) -> Void)?
        queue.fetch = { completion in capturedCompletion = completion }

        queue.play()          // 发起 fetch（挂起，不返回）
        queue.clear()         // 切源清空
        capturedCompletion?(.success([makeSong(songId: 1)]))  // 旧回调返回

        XCTAssertTrue(queue.queue.isEmpty)
        XCTAssertFalse(queue.isFetching)
    }

    func testStaleFetchFailureAfterClearIsDiscarded() {
        let queue = FMRadioQueue()
        var capturedCompletion: ((Result<[FMSong], Error>) -> Void)?
        queue.fetch = { completion in capturedCompletion = completion }

        queue.play()          // 发起 fetch（挂起，不返回）
        queue.clear()         // 切源清空
        capturedCompletion?(.failure(FMError.network))  // 旧 failure 回调返回

        XCTAssertTrue(queue.queue.isEmpty)
        XCTAssertEqual(queue.consecutiveFailures, 0)
        XCTAssertFalse(queue.isFetching)
        XCTAssertFalse(queue.isStopped)
    }

    func testNoConcurrentFetchWhileOneIsInFlight() {
        let queue = FMRadioQueue()
        var fetchCount = 0
        queue.fetch = { completion in fetchCount += 1 }

        queue.play()
        queue.play()   // 在途时不重复拉取
        queue.skip()   // skip 也不并发拉取

        XCTAssertEqual(fetchCount, 1)
        XCTAssertTrue(queue.isFetching)
    }
}
