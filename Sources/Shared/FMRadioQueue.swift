import Foundation

/// 在线电台拉取/队列错误。
enum FMError: Error {
    case network
    case emptyData
    case decodeFailed
}

/// 在线电台队列：管理待播歌曲、拉取补给、单曲过滤、失败停止与并发防护。
/// 假定仅主线程访问；fetch 完成回调由调用方保证回主线程（见 spec §5.2 线程模型）。
final class FMRadioQueue {
    typealias Fetch = (@escaping (Result<[FMSong], Error>) -> Void) -> Void

    /// 拉取闭包（生产用 URLSession 实现；测试注入假数据）。
    var fetch: Fetch = { _ in }

    /// fetch 成功且队列非空时回调（外部据此开始播放）。
    var onSongsAvailable: (() -> Void)?
    /// 单次拉取失败（含空数组）时回调——外部据此把播放意图置回 false。
    var onFetchFailed: (() -> Void)?
    /// 连续失败达到阈值、播放停止时回调。
    var onPlaybackStopped: (() -> Void)?

    private(set) var queue: [FMSong] = []
    private(set) var isFetching = false
    private(set) var consecutiveFailures = 0
    private(set) var isStopped = false

    /// 当前应播放的歌曲（播放中保留在队首）。
    var currentSong: FMSong? { queue.first }

    /// 连续失败停止阈值（防一批坏 URL 造成无限请求热循环，spec §5.2）。
    private let failureLimit = 5

    /// 递增以作废在途 fetch 的过期回调（spec §5.2 并发防护）。
    private var generation = 0

    /// 播放意图：队列空则发起补拉；队列非空或已在途时无操作。
    /// 已因连续失败停止时，用户再次播放视为重试（解除停止状态）。
    func play() {
        if isStopped { resetFailureState() }
        guard queue.isEmpty, !isFetching else { return }
        requestBatch()
    }

    /// 放弃当前歌曲（队首出队）；队列为空则发起补拉（无限播放）。
    func skip() {
        if !queue.isEmpty { queue.removeFirst() }
        guard !isStopped, !isFetching else { return }
        if queue.isEmpty { requestBatch() }
    }

    /// 切源/重置：清空队列与全部状态，并作废在途 fetch。
    func clear() {
        generation &+= 1
        queue.removeAll()
        isFetching = false
        consecutiveFailures = 0
        isStopped = false
    }

    /// 解除连续失败停止状态（用户手动重试），保留现有队列。
    func resetFailureState() {
        consecutiveFailures = 0
        isStopped = false
    }

    /// 过滤缺失/非法 src 的条目（单曲跳过）：仅保留 http/https 可播歌曲。
    static func filterPlayable(_ songs: [FMSong]) -> [FMSong] {
        songs.filter { song in
            guard let src = song.src, let url = URL(string: src) else { return false }
            return url.scheme == "http" || url.scheme == "https"
        }
    }

    // MARK: - Private

    private func requestBatch() {
        isFetching = true
        let gen = generation
        fetch { [weak self] result in
            guard let self, gen == self.generation else { return }
            self.isFetching = false
            switch result {
            case .success(let songs):
                let playable = Self.filterPlayable(songs)
                if playable.isEmpty {
                    self.recordFailure()
                } else {
                    self.consecutiveFailures = 0
                    self.queue.append(contentsOf: playable)
                    self.onSongsAvailable?()
                }
            case .failure:
                self.recordFailure()
            }
        }
    }

    private func recordFailure() {
        consecutiveFailures += 1
        onFetchFailed?()
        if consecutiveFailures >= failureLimit {
            isStopped = true
            onPlaybackStopped?()
        }
    }
}
