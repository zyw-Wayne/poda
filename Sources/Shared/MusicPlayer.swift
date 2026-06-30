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
        get { UserDefaults.standard.double(forKey: "sharedVolume") }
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
        let url = URL(fileURLWithPath: musicFolder)
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)
        var found: [URL] = []
        while let file = enumerator?.nextObject() as? URL {
            if supported.contains(file.pathExtension.lowercased()) { found.append(file) }
        }
        songs = found.shuffled()
        songCount = songs.count
        currentIndex = 0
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
