import Foundation

/// Result of a lyrics lookup.
struct LyricsResult {
    /// Synced lines, empty when only plain lyrics exist.
    let syncedLines: [LyricLine]
    /// Plain (unsynced) lyrics, if any.
    let plainLyrics: String?
    /// True when the track is instrumental (no lyrics at all).
    let instrumental: Bool
}

/// Fetches synced lyrics from LRCLIB (https://lrclib.net), a free lyrics
/// database. No API key, no account — one GET per track, cached in memory.
final class LRCLIBClient {
    static let shared = LRCLIBClient()

    private var cache: [String: LyricsResult] = [:]
    private let session = URLSession(configuration: .default)
    private let cacheQueue = DispatchQueue(label: "dev.lumina.lrclib.cache")

    private init() {}

    /// Fetches lyrics for a track. Calls back on the main thread.
    func fetchLyrics(
        artist: String,
        title: String,
        album: String,
        duration: TimeInterval,
        trackID: String,
        completion: @escaping (LyricsResult?) -> Void
    ) {
        let cached: LyricsResult? = cacheQueue.sync { cache[trackID] }
        if let cached {
            DispatchQueue.main.async { completion(cached) }
            return
        }

        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "album_name", value: album),
            URLQueryItem(name: "duration", value: String(Int(duration.rounded()))),
        ]
        guard let url = components.url else {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        session.dataTask(with: url) { [weak self] data, response, _ in
            guard let self,
                  let data,
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let syncedText = json["syncedLyrics"] as? String
            let plainText = json["plainLyrics"] as? String
            let instrumental = json["instrumental"] as? Bool ?? false
            let syncedLines = syncedText.map { LyricsParser.parse($0) } ?? []
            let result = LyricsResult(
                syncedLines: syncedLines,
                plainLyrics: plainText,
                instrumental: instrumental
            )
            self.cacheQueue.async { self.cache[trackID] = result }
            DispatchQueue.main.async { completion(result) }
        }.resume()
    }
}
