import AVFoundation
import Observation
import SwiftModCore
import SwiftModFormats
import SwiftModEngine

@Observable
@MainActor
final class PlayerModel {

    // MARK: - Public state (observed by views)

    var module: Module?
    var filename: String?
    var isPlaying: Bool = false
    var hasSession: Bool = false   // true while a session is active (playing or paused)
    var currentOrder: Int = 0
    var currentRow: Int = 0
    var tempo: Int = 125
    var speed: Int = 6
    var errorMessage: String?

    // MARK: - Playlist

    var playlist: [URL] = []
    var playlistCurrentIndex: Int? = nil

    // MARK: - Private

    private var session: AudioSession?
    private var positionTask: Task<Void, Never>?

    // MARK: - File loading

    /// Load and immediately start playing a single file. Does not affect the playlist.
    func load(url: URL) {
        stop()
        playlistCurrentIndex = nil
        internalLoad(url: url)
    }

    /// Append URLs to the playlist without affecting current playback.
    func addToPlaylist(urls: [URL]) {
        playlist.append(contentsOf: urls)
    }

    /// Jump to a playlist item, load it, and start playing.
    func playPlaylistItem(at index: Int) {
        guard index < playlist.count else { return }
        stop()
        playlistCurrentIndex = index
        internalLoad(url: playlist[index])
        play()
    }

    private func internalLoad(url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            module = try MODLoader.load(data)
            filename = url.lastPathComponent
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            module = nil
            filename = nil
        }
    }

    // MARK: - Transport

    func play() {
        guard let module else { return }
        if hasSession {
            try? session?.resume()
            isPlaying = true
            startPositionPolling()
            return
        }

        do {
            session = try AudioSession(module: module)
            isPlaying = true
            hasSession = true
            errorMessage = nil
            startPositionPolling()
        } catch {
            errorMessage = error.localizedDescription
            tearDown()
        }
    }

    func pause() {
        guard hasSession else { return }
        if isPlaying {
            session?.pause()
            isPlaying = false
            positionTask?.cancel()
            positionTask = nil
        } else {
            play()
        }
    }

    func stop() {
        positionTask?.cancel()
        positionTask = nil
        tearDown()
        currentOrder = 0
        currentRow = 0
    }

    // MARK: - Private

    private func tearDown() {
        session = nil   // AudioSession.deinit stops the engine
        isPlaying = false
        hasSession = false
    }

    private func startPositionPolling() {
        positionTask?.cancel()
        positionTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, let s = self.session else { break }
                self.currentOrder = s.orderIndex
                self.currentRow = s.rowIndex
                self.tempo = s.tempo
                self.speed = s.speed
                if s.isFinished {
                    if let idx = self.playlistCurrentIndex, idx + 1 < self.playlist.count {
                        // Auto-advance to next playlist item
                        let next = idx + 1
                        self.tearDown()
                        self.playlistCurrentIndex = next
                        self.internalLoad(url: self.playlist[next])
                        self.play()
                    } else {
                        self.tearDown()
                    }
                    break
                }
                try? await Task.sleep(nanoseconds: 33_000_000)  // ~30 fps
            }
        }
    }
}
