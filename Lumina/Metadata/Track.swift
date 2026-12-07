import AppKit

/// Which player the current track came from.
enum PlayerKind: String {
    case none
    case spotify
    case appleMusic

    var label: String {
        switch self {
        case .none: return "No player"
        case .spotify: return "Spotify"
        case .appleMusic: return "Apple Music"
        }
    }
}

/// Repeat state of the active player.
enum RepeatMode: String {
    case off
    case track
    case all
}

/// One now-playing track, as read from Spotify or Apple Music.
/// Equality is by identity (title + artist + album) so artwork reloads
/// and lyric fetches only happen when the song actually changes.
struct Track: Equatable {
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    var position: TimeInterval
    var isPlaying: Bool
    var shuffle: Bool
    var repeatMode: RepeatMode
    var player: PlayerKind
    var artwork: NSImage?
    var artworkURL: URL?

    var id: String { "\(artist) — \(title) — \(album)" }

    var formattedPosition: String { Track.formatTime(position) }
    var formattedDuration: String { Track.formatTime(duration) }

    static func == (lhs: Track, rhs: Track) -> Bool {
        lhs.id == rhs.id
    }

    static func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }

    /// Placeholder track shown when nothing is playing.
    static var idle: Track {
        Track(
            title: "Nothing playing",
            artist: "Play something on Spotify or Apple Music",
            album: "",
            duration: 0,
            position: 0,
            isPlaying: false,
            shuffle: false,
            repeatMode: .off,
            player: .none,
            artwork: nil,
            artworkURL: nil
        )
    }
}
