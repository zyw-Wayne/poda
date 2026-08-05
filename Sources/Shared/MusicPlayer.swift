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

/// 播放本地文件夹音乐（AVAudioPlayer）或在线电台流（AVPlayer）的共享播放器。
/// 对外接口不变，内部按 `PomodoroSettings.useOnlineSource` 路由到双引擎；
/// 白噪音互斥、休息暂停/恢复等机制经 `play()/stop()` 自动适用（spec §4.1）。
final class MusicPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = MusicPlayer()

    @Published private(set) var isPlaying = false
    @Published private(set) var currentSong: String?
    @Published private(set) var songCount: Int = 0
    /// Shared volume, synced with noise slider via UserDefaults.
    var sharedVolume: Double {
        get {
            let v = UserDefaults.standard.double(forKey: "sharedVolume")
            return v == 0 ? 0.3 : v
        }
        set { UserDefaults.standard.set(newValue, forKey: "sharedVolume") }
    }
    @Published var musicFolder: String = "" {
        didSet { UserDefaults.standard.set(musicFolder, forKey: "musicFolder"); scanFolder() }
    }

    // MARK: - 本地引擎（AVAudioPlayer，完全保留）

    private var audioPlayer: AVAudioPlayer?
    private var songs: [URL] = []
    private var currentIndex: Int = 0

    private let supported: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "ogg", "wma"]

    // MARK: - 在线引擎（AVPlayer + FMRadioQueue，spec §5.2）

    private let onlineQueue = FMRadioQueue()
    private var player: AVPlayer?
    private var currentItem: AVPlayerItem?
    /// 连续单曲播放失败计数（防一批坏 URL 造成无限请求热循环）。
    private var consecutivePlayFailures = 0
    private let playFailureLimit = 5
    private var itemObservers: [NSKeyValueObservation] = []
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?

    /// 在线电台 API 地址与单批拉取数量。
    private let fmEndpoint = URL(string: "https://www.indie.cn/queyueapi/music/song/random/30")!

    private var useOnlineSource: Bool { PomodoroSettings.shared.useOnlineSource }

    private override init() {
        super.init()
        if let saved = UserDefaults.standard.string(forKey: "musicFolder") {
            musicFolder = saved  // didSet triggers scanFolder()
        }
        setupOnlineQueue()
    }

    // MARK: - 扫描 / 选文件夹（本地）

    func scanFolder() {
        guard !musicFolder.isEmpty else { songs = []; songCount = 0; return }
        guard FileManager.default.fileExists(atPath: musicFolder) else { return }
        // Scan on background thread to avoid UI freeze on large folders
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let url = URL(fileURLWithPath: self.musicFolder)
            let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)
            var found: [URL] = []
            while let file = enumerator?.nextObject() as? URL {
                if self.supported.contains(file.pathExtension.lowercased()) { found.append(file) }
            }
            let shuffled = found.shuffled()
            DispatchQueue.main.async {
                self.songs = shuffled
                self.songCount = shuffled.count
                self.currentIndex = 0
            }
        }
    }

    func pickFolder() {
        DispatchQueue.main.async {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = true
            panel.message = "选择音乐文件夹"
            panel.prompt = "选择"
            panel.directoryURL = FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first
            guard panel.runModal() == .OK, let url = panel.url else { return }
            self.musicFolder = url.path
            // Scan is async; auto-play once ready
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                if self?.songCount ?? 0 > 0 { self?.play() }
            }
        }
    }

    // MARK: - 公共接口（按音源路由）

    /// Play from current index (local) or fetch and stream (online). Stops noise first.
    func play() {
        if NoiseGenerator.shared.isPlaying { NoiseGenerator.shared.stop() }
        if useOnlineSource {
            playOnline()
        } else {
            playLocal()
        }
    }

    /// Sync volume with the shared slider (routes to the active engine).
    func setVolume(_ volume: Double) {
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
        consecutivePlayFailures = 0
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
        if !songs.isEmpty {
            currentIndex = (currentIndex + 1) % songs.count
            playCurrent()
        }
    }

    /// Uses AVAudioPlayer for direct file playback — no format conversion, best quality.
    private func playCurrent() {
        guard isPlaying, !songs.isEmpty else { return }
        // Ensure previous player is cleaned up
        audioPlayer?.stop()
        audioPlayer = nil

        let url = songs[currentIndex]
        currentSong = url.lastPathComponent

        guard let player = try? AVAudioPlayer(contentsOf: url) else { scheduleNext(); return }
        player.delegate = self
        let vol = sharedVolume == 0 ? 0.3 : sharedVolume
        player.volume = Float(vol)
        player.play()
        audioPlayer = player
    }

    private func scheduleNext() {
        guard isPlaying else { return }
        currentIndex = (currentIndex + 1) % songs.count
        playCurrent()
    }

    // MARK: - 在线引擎

    private func setupOnlineQueue() {
        onlineQueue.fetch = { [weak self] completion in
            self?.fetchRemoteSongs(completion: completion)
        }
        onlineQueue.onSongsAvailable = { [weak self] in
            self?.playFirstOnlineIfNeeded()
        }
        onlineQueue.onFetchFailed = { [weak self] in
            self?.isPlaying = false
            self?.currentSong = nil
        }
        onlineQueue.onPlaybackStopped = { [weak self] in
            self?.isPlaying = false
            self?.currentSong = nil
        }
    }

    private func playOnline() {
        consecutivePlayFailures = 0   // 用户手动播放 = 重试意图：解除停止状态（review #1）
        isPlaying = true
        onlineQueue.play()          // 队列空则补拉；非空 no-op
        playFirstOnlineIfNeeded()   // 恢复场景：队列已有歌则直接播
    }

    private func skipOnline(manual: Bool) {
        if manual { consecutivePlayFailures = 0 }
        onlineQueue.skip()          // 出队；队列空则补拉
        playFirstOnlineIfNeeded()
    }

    private func playFirstOnlineIfNeeded() {
        guard isPlaying, let song = onlineQueue.currentSong else { return }
        playOnlineSong(song)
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
        player?.volume = Float(sharedVolume == 0 ? 0.3 : sharedVolume)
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
        itemObservers.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            self?.handleItemStatus(item)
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
        itemObservers.removeAll()
    }

    private func handleItemStatus(_ item: AVPlayerItem) {
        // 防御：忽略已替换的旧 item 的迟到回调
        guard item === currentItem else { return }
        switch item.status {
        case .readyToPlay:
            consecutivePlayFailures = 0
        case .failed:
            handlePlayFailure()
        default:
            break
        }
    }

    private func handlePlayEnded() {
        guard isPlaying else { return }
        skipOnline(manual: false)   // 播完自动下一首，不清失败计数
    }

    /// 单曲失败（加载期 status==.failed 或播放期 failedToPlayToEndTime）：跳过，
    /// 连续 ≥5 首失败则停止播放（防坏 URL 热循环）。
    private func handlePlayFailure() {
        guard isPlaying else { return }
        consecutivePlayFailures += 1
        if consecutivePlayFailures >= playFailureLimit {
            isPlaying = false
            currentSong = nil
            onlineQueue.skip()   // 坏歌出队，避免用户重试卡在同一首（review #1）
            return
        }
        skipOnline(manual: false)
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
            self?.scheduleNext()
        }
    }
}
