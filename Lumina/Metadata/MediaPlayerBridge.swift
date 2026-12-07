import AppKit

/// Talks to Spotify and Apple Music through AppleScript (no private APIs).
/// Reads the current track, artwork, position and shuffle/repeat state, and
/// sends playback commands (play/pause, skip, seek, shuffle, repeat).
/// All AppleScript runs on the main thread — NSAppleScript is not safe off it.
final class MediaPlayerBridge {
    static let shared = MediaPlayerBridge()

    private var compiledScripts: [String: NSAppleScript] = [:]
    private var artworkCache: [String: NSImage] = [:]
    private let artworkCacheQueue = DispatchQueue(label: "dev.lumina.artwork.cache")

    private init() {}

    // MARK: - Player detection

    private var isSpotifyRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.spotify.client" }
    }

    private var isMusicRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.apple.Music" }
    }

    /// The player to talk to right now: the one that is playing, else the one
    /// that was active last, else whichever is running.
    func activePlayer(lastPlayer: PlayerKind) -> PlayerKind {
        if isSpotifyRunning, isPlaying(.spotify) { return .spotify }
        if isMusicRunning, isPlaying(.appleMusic) { return .appleMusic }
        if lastPlayer != .none {
            if lastPlayer == .spotify, isSpotifyRunning { return .spotify }
            if lastPlayer == .appleMusic, isMusicRunning { return .appleMusic }
        }
        if isSpotifyRunning { return .spotify }
        if isMusicRunning { return .appleMusic }
        return .none
    }

    private func isPlaying(_ player: PlayerKind) -> Bool {
        let app = player == .spotify ? "Spotify" : "Music"
        let result = runScript("""
            tell application "\(app)"
                if it is running then
                    return (player state as string)
                end if
            end tell
            return "stopped"
            """)
        return result == "playing"
    }

    // MARK: - Reading

    /// Reads the current track from the active player (metadata only — no artwork).
    func fetchNowPlaying(player: PlayerKind) -> Track? {
        guard player != .none else { return nil }
        let app = player == .spotify ? "Spotify" : "Music"
        let raw: String
        if player == .spotify {
            raw = runScript("""
                tell application "Spotify"
                    if it is running then
                        if player state is playing or player state is paused then
                            set tName to name of current track
                            set tArtist to artist of current track
                            set tAlbum to album of current track
                            set tArtwork to artwork url of current track
                            set tPos to player position
                            set tDur to duration of current track
                            set tState to player state as string
                            set tShuffle to shuffling as string
                            set tRepeat to repeating as string
                            return tName & "\n" & tArtist & "\n" & tAlbum & "\n" & tArtwork & "\n" & tPos & "\n" & tDur & "\n" & tState & "\n" & tShuffle & "\n" & tRepeat
                        end if
                    end if
                end tell
                return ""
                """)
        } else {
            raw = runScript("""
                tell application "Music"
                    if it is running then
                        if player state is playing or player state is paused then
                            set tName to name of current track
                            set tArtist to artist of current track
                            set tAlbum to album of current track
                            set tPos to player position
                            set tDur to duration of current track
                            set tState to player state as string
                            set tShuffle to shuffle enabled as string
                            set tRepeat to song repeat as string
                            return tName & "\n" & tArtist & "\n" & tAlbum & "\n" & "" & "\n" & tPos & "\n" & tDur & "\n" & tState & "\n" & tShuffle & "\n" & tRepeat
                        end if
                    end if
                end tell
                return ""
                """)
        }
        guard !raw.isEmpty else { return nil }
        let parts = raw.components(separatedBy: "\n")
        guard parts.count >= 9 else { return nil }
        let title = parts[0], artist = parts[1], album = parts[2]
        let artworkURL = URL(string: parts[3])
        let position = Double(parts[4]) ?? 0
        let duration = Double(parts[5]) ?? 0
        let isPlaying = parts[6] == "playing"
        let shuffle = parts[7] == "true"
        let repeatMode: RepeatMode
        switch parts[8] {
        case "one", "track": repeatMode = .track
        case "all", "true": repeatMode = .all
        default: repeatMode = .off
        }
        guard !title.isEmpty else { return nil }
        return Track(
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            position: position,
            isPlaying: isPlaying,
            shuffle: shuffle,
            repeatMode: repeatMode,
            player: player,
            artwork: nil,
            artworkURL: artworkURL
        )
    }

    /// Loads artwork for a track: Spotify artwork URL over the network,
    /// Apple Music artwork as raw data through AppleScript.
    func fetchArtwork(for track: Track, completion: @escaping (NSImage?) -> Void) {
        let cached: NSImage? = artworkCacheQueue.sync { artworkCache[track.id] }
        if let cached {
            completion(cached)
            return
        }
        if track.player == .spotify, let url = track.artworkURL {
            URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                guard let self, let data, let image = NSImage(data: data) else {
                    DispatchQueue.main.async { completion(nil) }
                    return
                }
                self.artworkCacheQueue.async { self.artworkCache[track.id] = image }
                DispatchQueue.main.async { completion(image) }
            }.resume()
            return
        }
        if track.player == .appleMusic {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }
                let image = self.musicArtworkData().flatMap { NSImage(data: $0) }
                if let image {
                    self.artworkCacheQueue.async { self.artworkCache[track.id] = image }
                }
                DispatchQueue.main.async { completion(image) }
            }
            return
        }
        completion(nil)
    }

    private func musicArtworkData() -> Data? {
        // AppleScript must run on the main thread.
        guard Thread.isMainThread else {
            return DispatchQueue.main.sync { musicArtworkData() }
        }
        let script = compiledScript(named: "musicArtwork", source: """
            tell application "Music"
                if it is running then
                    if player state is playing or player state is paused then
                        try
                            return data of artwork 1 of current track
                        end try
                    end if
                end if
            end tell
            return ""
            """)
        var error: NSDictionary?
        guard let descriptor = script.executeAndReturnError(&error) else { return nil }
        if let data = descriptor.data, !data.isEmpty { return data }
        return descriptor.coerce(toDescriptorType: typeData)?.data
    }

    // MARK: - Commands

    func playPause(player: PlayerKind) {
        sendCommand("playpause", to: player)
    }

    func nextTrack(player: PlayerKind) {
        sendCommand("next track", to: player)
    }

    func previousTrack(player: PlayerKind) {
        sendCommand("previous track", to: player)
    }

    func seekBy(seconds: TimeInterval, player: PlayerKind) {
        let app = player == .spotify ? "Spotify" : "Music"
        let delta = seconds >= 0 ? "+ \(Int(seconds))" : "- \(Int(-seconds))"
        _ = runScript("""
            tell application "\(app)"
                if it is running then
                    set player position to (player position \(delta))
                end if
            end tell
            """)
    }

    func seek(to position: TimeInterval, player: PlayerKind) {
        let app = player == .spotify ? "Spotify" : "Music"
        _ = runScript("""
            tell application "\(app)"
                if it is running then
                    set player position to \(position)
                end if
            end tell
            """)
    }

    func toggleShuffle(player: PlayerKind) {
        if player == .spotify {
            _ = runScript("""
                tell application "Spotify"
                    if it is running then
                        set shuffling to not shuffling
                    end if
                end tell
                """)
        } else {
            _ = runScript("""
                tell application "Music"
                    if it is running then
                        set shuffle enabled to not shuffle enabled
                    end if
                end tell
                """)
        }
    }

    func cycleRepeat(player: PlayerKind) {
        if player == .spotify {
            _ = runScript("""
                tell application "Spotify"
                    if it is running then
                        set repeating to not repeating
                    end if
                end tell
                """)
        } else {
            _ = runScript("""
                tell application "Music"
                    if it is running then
                        if song repeat is off then
                            set song repeat to all
                        else if song repeat is all then
                            set song repeat to one
                        else
                            set song repeat to off
                        end if
                    end if
                end tell
                """)
        }
    }

    private func sendCommand(_ command: String, to player: PlayerKind) {
        let app = player == .spotify ? "Spotify" : "Music"
        _ = runScript("""
            tell application "\(app)"
                if it is running then
                    \(command)
                end if
            end tell
            """)
    }

    // MARK: - AppleScript plumbing

    @discardableResult
    private func runScript(_ source: String) -> String {
        let script = compiledScript(named: source, source: source)
        var error: NSDictionary?
        guard let descriptor = script.executeAndReturnError(&error) else { return "" }
        return descriptor.stringValue ?? ""
    }

    private func compiledScript(named name: String, source: String) -> NSAppleScript {
        if let cached = compiledScripts[name] { return cached }
        let script = NSAppleScript(source: source) ?? NSAppleScript(source: "return \"\"")!
        _ = script.compileAndReturnError(nil)
        compiledScripts[name] = script
        return script
    }
}
