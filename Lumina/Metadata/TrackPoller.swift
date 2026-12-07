import Foundation
import Combine

/// Polls the active music player and publishes the current track.
/// Artwork and lyrics are fetched only when the track actually changes.
final class TrackPoller: ObservableObject {
    static let shared = TrackPoller()

    @Published private(set) var track: Track = .idle
    @Published private(set) var lyrics: LyricsResult?

    private let bridge = MediaPlayerBridge.shared
    private var timer: Timer?
    private var lastTrackID: String?
    private var lastPlayer: PlayerKind = .none

    private init() {}

    func start() {
        guard timer == nil else { return }
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Player commands (forwarded to the bridge)

    func playPause() { bridge.playPause(player: track.player) }
    func nextTrack() { bridge.nextTrack(player: track.player) }
    func previousTrack() { bridge.previousTrack(player: track.player) }
    func seekBy(seconds: TimeInterval) { bridge.seekBy(seconds: seconds, player: track.player) }
    func seek(to position: TimeInterval) { bridge.seek(to: position, player: track.player) }
    func toggleShuffle() { bridge.toggleShuffle(player: track.player) }
    func cycleRepeat() { bridge.cycleRepeat(player: track.player) }

    // MARK: - Polling

    private func tick() {
        let player = bridge.activePlayer(lastPlayer: lastPlayer)
        guard player != .none else {
            if track.player != .none { track = .idle }
            lastPlayer = .none
            return
        }
        lastPlayer = player
        guard var fresh = bridge.fetchNowPlaying(player: player) else {
            if track.player != .none { track = .idle }
            return
        }

        if fresh.id != lastTrackID {
            // New song: keep the old artwork until the new one loads.
            lastTrackID = fresh.id
            lyrics = nil
            let previousArtwork = track.id == fresh.id ? track.artwork : nil
            fresh.artwork = previousArtwork
            track = fresh
            fetchArtwork(for: fresh)
            fetchLyrics(for: fresh)
        } else {
            // Same song: just update position / play state / shuffle / repeat.
            var updated = track
            updated.position = fresh.position
            updated.isPlaying = fresh.isPlaying
            updated.shuffle = fresh.shuffle
            updated.repeatMode = fresh.repeatMode
            updated.duration = fresh.duration
            track = updated
        }
    }

    private func fetchArtwork(for track: Track) {
        bridge.fetchArtwork(for: track) { [weak self] image in
            guard let self, self.track.id == track.id else { return }
            var updated = self.track
            updated.artwork = image
            self.track = updated
        }
    }

    private func fetchLyrics(for track: Track) {
        LRCLIBClient.shared.fetchLyrics(
            artist: track.artist,
            title: track.title,
            album: track.album,
            duration: track.duration,
            trackID: track.id
        ) { [weak self] result in
            guard let self, self.track.id == track.id else { return }
            self.lyrics = result
        }
    }
}
