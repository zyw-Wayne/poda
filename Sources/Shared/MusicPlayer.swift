import AVFoundation
import AppKit

/// Plays random music files using AVAudioPlayer for best quality (native decoding).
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

    private var audioPlayer: AVAudioPlayer?
    private var songs: [URL] = []
    private var currentIndex: Int = 0

    private let supported: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "ogg", "wma"]

    private override init() {
        super.init()
        if let saved = UserDefaults.standard.string(forKey: "musicFolder") {
            musicFolder = saved  // didSet triggers scanFolder()
        }
    }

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

    /// Play from current index. Stops noise first.
    func play() {
        guard !songs.isEmpty else { return }
        if NoiseGenerator.shared.isPlaying { NoiseGenerator.shared.stop() }
        isPlaying = true
        playCurrent()
    }

    /// Sync volume with the shared slider.
    func setVolume(_ volume: Double) {
        audioPlayer?.volume = Float(volume)
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        currentSong = nil
    }

    /// Skip to next random song.
    func skip() {
        audioPlayer?.stop()
        audioPlayer = nil
        if !songs.isEmpty {
            currentIndex = (currentIndex + 1) % songs.count
            playCurrent()
        }
    }

    // MARK: - Private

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
}

// MARK: - AVAudioPlayerDelegate

extension MusicPlayer {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.scheduleNext()
        }
    }
}
