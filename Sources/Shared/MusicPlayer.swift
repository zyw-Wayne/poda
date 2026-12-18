import AVFoundation
import AppKit

/// 在线电台歌曲（仅解码所需字段；未使用字段不解析）。
/// title/artist 为 Optional 以容错（缺失时显示占位符）；src 缺失/非法的
/// 条目由 FMRadioQueue 解码后过滤（单曲跳过）。
struct FMSong: Codable, Equatable {
    let title: String?
    let artist: String?
    let src: String?
}

/// 在线电台 API 响应信封：`{"code":200,"data":[...]}`。
private struct FMEnvelope: Decodable {
    let code: Int
    let data: [FMSong]
}

/// Counts consecutive single-track playback failures so a batch of bad URLs
/// cannot drive an endless request loop. Only a track that played all the way
/// through counts as success: an item reaching `readyToPlay` proves the URL
/// resolves, not that the stream stays alive.
struct PlaybackFailureTracker {
    let limit: Int
    private(set) var count = 0

    init(limit: Int) {
        self.limit = limit
    }

    mutating func recordSuccess() { count = 0 }

    mutating func reset() { count = 0 }

    /// Records a failure and returns true when playback must stop.
    mutating func recordFailure() -> Bool {
        count += 1
        return count >= limit
    }
}

/// 播放本地文件夹音乐（AVAudioPlayer）或在线电台流（AVPlayer）的共享播放器。
/// 对外接口不变，内部按 `PomodoroSettings.useOnlineSource` 路由到双引擎；
/// 白噪音互斥、休息暂停/恢复等机制经 `play()/stop()` 自动适用（spec §4.1）。
final class MusicPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = MusicPlayer()

    @Published private(set) var isPlaying = false
    @Published private(set) var currentSong: String?
    @Published private(set) var songCount: Int = 0
    /// Folder music. Writable so the settings page can change it; assigning
    /// rescans and updates the persisted path.
    @Published var musicFolder: String = "" {
        didSet {
            UserDefaults.standard.set(musicFolder, forKey: "musicFolder")
            scanFolder()
        }
    }

    /// Extensions AVFoundation can actually decode on macOS. `ogg` and `wma`
    /// were advertised before even though they can never be opened, which made
    /// a folder full of them hit the skip path on every track.
    static let supportedExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "flac"]

    private static let volumeKey = "sharedVolume"

    /// Cached so the slider can update live without a UserDefaults write per
    /// drag event (cfprefsd round-trips on every change).
    private var volume: Double

    /// Shared volume, synced with the noise slider. `0` is a valid (muted)
    /// value, so "not set yet" is detected by the key's absence, not the value.
    var sharedVolume: Double { volume }

    /// Persists the volume. Called once when the drag ends, not per event.
    func setSharedVolume(_ value: Double) {
        volume = value
        UserDefaults.standard.set(value, forKey: Self.volumeKey)
    }

    // MARK: - 本地引擎（AVAudioPlayer）

    private var audioPlayer: AVAudioPlayer?
    private var songs: [URL] = []
    private var currentIndex: Int = 0

    /// Suppresses the scan triggered by the initial folder assignment; nothing
    /// is enumerated until the panel or a play request needs the track list.
    private var scanSuppressed = true
    private var hasScanned = false
    /// Incremented per scan so a slow earlier scan cannot overwrite a newer one.
    private var scanGeneration = 0
    /// Set when playback was requested before the track list was ready, so the
    /// scan completion can start it instead of guessing a fixed delay.
    private var pendingAutoplay = false

    // MARK: - 在线引擎（AVPlayer + FMRadioQueue，spec §5.2）

    private let onlineQueue = FMRadioQueue()
    private var player: AVPlayer?
    private var currentItem: AVPlayerItem?
    /// 连续单曲播放失败计数（防一批坏 URL 造成无限请求热循环）。
    private var failures = PlaybackFailureTracker(limit: 5)
    private var itemObservers: [NSKeyValueObservation] = []
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var stallObserver: NSObjectProtocol?

    /// 在线电台 API 地址与单批拉取数量。
    private let fmEndpoint = URL(string: "https://www.indie.cn/queyueapi/music/song/random/30")!

    private var useOnlineSource: Bool { PomodoroSettings.shared.useOnlineSource }

    private override init() {
        volume = (UserDefaults.standard.object(forKey: Self.volumeKey) as? Double) ?? 0.3
        super.init()
        musicFolder = UserDefaults.standard.string(forKey: "musicFolder") ?? ""
        scanSuppressed = false
        setupOnlineQueue()
    }

    // MARK: - 扫描 / 选文件夹（本地）

    /// Enumerates the saved folder once, lazily. Called when the panel appears
    /// so the footer can show a track count without scanning at launch.
    func prepare() {
        guard !hasScanned, !musicFolder.isEmpty, !useOnlineSource else { return }
        scanFolder()
    }

    func scanFolder() {
        guard !scanSuppressed else { return }
        hasScanned = true
        scanGeneration &+= 1
        let generation = scanGeneration
        let folder = musicFolder

        guard !folder.isEmpty else {
            songs = []
            songCount = 0
            return
        }
        guard FileManager.default.fileExists(atPath: folder) else {
            songs = []
            songCount = 0
            return
        }

        // Scan on a background queue to avoid freezing the panel on large folders.
        // The path is captured, so the background pass never reads published state.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = Self.enumerateTracks(in: folder)
            DispatchQueue.main.async {
                guard let self, generation == self.scanGeneration else { return }
                self.songs = found
                self.songCount = found.count
                self.currentIndex = 0
                if self.pendingAutoplay {
                    self.pendingAutoplay = false
                    if !found.isEmpty { self.play() }
                }
            }
        }
    }

    /// Collects supported tracks under `folder`, shuffled.
    private static func enumerateTracks(in folder: String) -> [URL] {
        let url = URL(fileURLWithPath: folder)
        guard let enumerator = FileManager.default.enumerator(at: url,
                                                              includingPropertiesForKeys: nil) else {
            return []
        }
        var found: [URL] = []
        while let file = enumerator.nextObject() as? URL {
            if supportedExtensions.contains(file.pathExtension.lowercased()) {
                found.append(file)
            }
        }
        return found.shuffled()
    }

    func pickFolder() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.pickFolder() }
            return
        }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.message = "选择音乐文件夹"
        panel.prompt = "选择"
        panel.directoryURL = FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first
        // Asynchronous instead of `runModal()`: a modal loop blocks the app's
        // main run loop, so the countdown, menu bar label and phase transitions
        // all stall while the picker is open. `begin` keeps them running.
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            // Play as soon as the scan installs its results; the old code
            // guessed 0.3 s, which either played nothing (slow disk) or played
            // the previous folder's tracks (fast disk, count still stale).
            self?.pendingAutoplay = true
            self?.musicFolder = url.path   // didSet -> scanFolder() -> autoplay
        }
    }

    // MARK: - 公共接口（按音源路由）

    /// Play from current index (local) or fetch and stream (online). Stops noise first.
    func play() {
        if NoiseGenerator.shared.isPlaying { NoiseGenerator.shared.stop() }
        if useOnlineSource {
            playOnline()
            return
        }
        guard !musicFolder.isEmpty else { return }
        if songs.isEmpty {
            // Track list not ready yet: scan now and start when it lands.
            pendingAutoplay = true
            scanFolder()
            return
        }
        playLocal()
    }

    /// Live level update: applies to the running engine and to the next track,
    /// but does not persist. `setSharedVolume` writes it once the drag ends.
    func setVolume(_ volume: Double) {
        self.volume = volume
        audioPlayer?.volume = Float(volume)
        player?.volume = Float(volume)
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        currentItem = nil
        detachObservers()
        pendingAutoplay = false
        isPlaying = false
        currentSong = nil
    }

    /// Skip to next random song (local) or next in FM queue (online).
    func skip() {
        if useOnlineSource {
            skipOnline(manual: true)
        } else {
            skipLocal()
        }
    }

    /// 切源清理：清空在线队列与播放器状态（spec §5.3）；本地 songs 保留。
    func clearOnlineState() {
        onlineQueue.clear()
        player?.replaceCurrentItem(with: nil)
        currentItem = nil
        detachObservers()
        failures.reset()
    }

    // MARK: - 本地引擎

    private func playLocal() {
        guard !songs.isEmpty else { return }
        isPlaying = true
        playCurrent()
    }

    private func skipLocal() {
        audioPlayer?.stop()
        audioPlayer = nil
        guard !songs.isEmpty else { return }
        currentIndex = (currentIndex + 1) % songs.count
        playCurrent()
    }

    /// Uses AVAudioPlayer for direct file playback — no format conversion, best quality.
    private func playCurrent() {
        guard isPlaying, !songs.isEmpty else { return }
        // Ensure previous player is cleaned up
        audioPlayer?.stop()
        audioPlayer = nil

        guard let opened = Self.firstPlayableTrack(in: songs, startingAt: currentIndex,
                                                   open: { try? AVAudioPlayer(contentsOf: $0) }) else {
            // Every track in the folder failed to open. Stop instead of
            // sweeping the list forever.
            isPlaying = false
            currentSong = nil
            return
        }

        currentIndex = opened.index
        currentSong = songs[opened.index].lastPathComponent
        let player = opened.player
        player.delegate = self
        player.volume = Float(volume)
        player.play()
        audioPlayer = player
    }

    /// Tries every track at most once, starting at `start` and wrapping, and
    /// returns the first one that opens. The previous implementation advanced
    /// with `% count` and recursed, so a folder whose files were all
    /// undecodable overflowed the stack.
    static func firstPlayableTrack(in songs: [URL], startingAt start: Int,
                                   open: (URL) -> AVAudioPlayer?) -> (index: Int, player: AVAudioPlayer)? {
        guard !songs.isEmpty else { return nil }
        for offset in 0..<songs.count {
            let index = (start + offset) % songs.count
            if let player = open(songs[index]) { return (index, player) }
        }
        return nil
    }

    // MARK: - 在线引擎

    private func setupOnlineQueue() {
        onlineQueue.fetch = { [weak self] completion in
            self?.fetchRemoteSongs(completion: completion)
        }
        onlineQueue.onSongsAvailable = { [weak self] in
            self?.playFirstOnlineIfNeeded()
        }
        // Both callbacks mean "there is nothing to play right now". Stopping only
        // the UI state left the last item's buffered audio running, and because
        // `isPlaying` was false the music button could no longer stop it.
        onlineQueue.onFetchFailed = { [weak self] in
            self?.stopOnlinePlayback()
        }
        onlineQueue.onPlaybackStopped = { [weak self] in
            self?.stopOnlinePlayback()
        }
    }

    private func playOnline() {
        failures.reset()   // 用户手动播放 = 重试意图：解除停止状态（review #1）
        isPlaying = true
        onlineQueue.play()          // 队列空则补拉；非空 no-op
        playFirstOnlineIfNeeded()   // 恢复场景：队列已有歌则直接播
    }

    private func skipOnline(manual: Bool) {
        if manual { failures.reset() }
        // Drop the audio before asking for more: skipping at the tail of the
        // queue used to leave the previous song playing until the refill
        // returned, and forever when it failed.
        teardownCurrentItem()
        onlineQueue.skip()          // 出队；队列空则补拉
        playFirstOnlineIfNeeded()
    }

    private func playFirstOnlineIfNeeded() {
        guard isPlaying, let song = onlineQueue.currentSong else { return }
        playOnlineSong(song)
    }

    /// Stops and releases the current item and its observers.
    private func teardownCurrentItem() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        currentItem = nil
        detachObservers()
        currentSong = nil
    }

    /// Explicit stop: releases the audio, then clears the published state.
    private func stopOnlinePlayback() {
        teardownCurrentItem()
        isPlaying = false
    }

    private func playOnlineSong(_ song: FMSong) {
        guard let src = song.src, let url = URL(string: src) else {
            // 不应发生（FMRadioQueue 已过滤非法 src）；防御性跳过
            handlePlayFailure()
            return
        }
        currentSong = Self.displayName(for: song)

        let item = AVPlayerItem(url: url)
        observe(item)
        if player == nil { player = AVPlayer() }
        player?.replaceCurrentItem(with: item)   // 旧 item 及缓冲随之释放（零持久化）
        currentItem = item
        player?.volume = Float(volume)
        player?.play()
    }

    /// 监听单曲播放结束与加载/播放失败（spec §5.2）。
    private func observe(_ item: AVPlayerItem) {
        detachObservers()
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            self?.handlePlayEnded()
        }
        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            self?.handlePlayFailure()
        }
        stallObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemPlaybackStalled, object: item, queue: .main
        ) { [weak self] _ in
            self?.handleStall()
        }
        itemObservers.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard let self else { return }
            // AVFoundation does not document the queue for KVO callbacks, and
            // the rest of this class (plus FMRadioQueue) is main-thread only.
            if Thread.isMainThread {
                self.handleItemStatus(item)
            } else {
                DispatchQueue.main.async { self.handleItemStatus(item) }
            }
        })
    }

    /// 移除当前 item 的全部观察者（通知 token + KVO），防止停止/切源后
    /// 最后一个 AVPlayerItem 因 observation 引用而驻留内存（review #2）。
    private func detachObservers() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        if let failObserver {
            NotificationCenter.default.removeObserver(failObserver)
            self.failObserver = nil
        }
        if let stallObserver {
            NotificationCenter.default.removeObserver(stallObserver)
            self.stallObserver = nil
        }
        itemObservers.removeAll()
    }

    private func handleItemStatus(_ item: AVPlayerItem) {
        // 防御：忽略已替换的旧 item 的迟到回调
        guard item === currentItem else { return }
        // `readyToPlay` deliberately does not reset the failure count: a CDN
        // that serves the URL and then dies mid-track reaches it on every song,
        // which is exactly the loop the breaker exists to stop.
        if item.status == .failed {
            handlePlayFailure()
        }
    }

    /// 弱网 stall 时 AVPlayer 停在 rate 0 且没有其它回调：界面显示正在播放，
    /// 实际没有声音。随机电台场景下直接换一首比等待恢复更符合预期。
    private func handleStall() {
        guard isPlaying else { return }
        skipOnline(manual: false)
    }

    private func handlePlayEnded() {
        guard isPlaying else { return }
        failures.recordSuccess()   // 完整播完一首 = 这批 URL 正常
        skipOnline(manual: false)
    }

    /// 单曲失败（加载期 status==.failed 或播放期 failedToPlayToEndTime）：跳过，
    /// 连续 ≥5 首失败则停止播放（防坏 URL 热循环）。
    private func handlePlayFailure() {
        guard isPlaying else { return }
        guard failures.recordFailure() else {
            skipOnline(manual: false)
            return
        }
        // Stop for real, not just in the UI state, and drop the bad song so a
        // manual retry does not land on it again.
        stopOnlinePlayback()
        onlineQueue.skip()
    }

    /// GET /queyueapi/music/song/random/30，回调回主线程（spec §5.2 线程模型）。
    private func fetchRemoteSongs(completion: @escaping (Result<[FMSong], Error>) -> Void) {
        var request = URLRequest(url: fmEndpoint)
        request.timeoutInterval = 10
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data, let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                DispatchQueue.main.async { completion(.failure(FMError.network)) }
                return
            }
            do {
                let envelope = try JSONDecoder().decode(FMEnvelope.self, from: data)
                guard envelope.code == 200 else {
                    DispatchQueue.main.async { completion(.failure(FMError.network)) }
                    return
                }
                DispatchQueue.main.async { completion(.success(envelope.data)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(FMError.decodeFailed)) }
            }
        }.resume()
    }

    /// 在线模式歌名显示："title - artist"（缺失用占位符，spec §5.2）。
    private static func displayName(for song: FMSong) -> String {
        let title = song.title ?? "未知歌曲"
        let artist = song.artist ?? "未知艺术家"
        return "\(title) - \(artist)"
    }
}

// MARK: - AVAudioPlayerDelegate

extension MusicPlayer {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.skipLocal()
        }
    }
}
