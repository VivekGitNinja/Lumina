import Foundation

/// One line of a synced (LRC) lyric sheet.
struct LyricLine: Identifiable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

/// Parses LRC-format synced lyrics (`[mm:ss.xx] lyric text`).
/// Metadata tags (`[ti:]`, `[ar:]`, `[offset:]`...) are ignored.
enum LyricsParser {
    static func parse(_ lrc: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        let timestampPattern = #"\[(\d+):(\d+(?:\.\d+)?)\]"#
        guard let regex = try? NSRegularExpression(pattern: timestampPattern) else { return [] }

        for rawLine in lrc.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            // Skip metadata tags like [ti:Song], [ar:Artist], [offset:100].
            if line.hasPrefix("[ti:") || line.hasPrefix("[ar:") || line.hasPrefix("[al:")
                || line.hasPrefix("[by:") || line.hasPrefix("[offset:") || line.hasPrefix("[length:") {
                continue
            }
            let nsLine = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }
            // The lyric text is whatever follows the last timestamp on the line.
            let lastMatch = matches.last!
            let textStart = lastMatch.range.location + lastMatch.range.length
            let text = textStart < nsLine.length
                ? nsLine.substring(from: textStart).trimmingCharacters(in: .whitespaces)
                : ""
            guard !text.isEmpty else { continue }
            for match in matches {
                let minutes = Double(nsLine.substring(with: match.range(at: 1))) ?? 0
                let seconds = Double(nsLine.substring(with: match.range(at: 2))) ?? 0
                lines.append(LyricLine(time: minutes * 60 + seconds, text: text))
            }
        }
        return lines.sorted { $0.time < $1.time }
    }

    /// Index of the line that should be highlighted at a given playback position.
    static func currentLineIndex(in lines: [LyricLine], at position: TimeInterval) -> Int? {
        guard !lines.isEmpty else { return nil }
        var low = 0
        var high = lines.count - 1
        var result: Int? = nil
        while low <= high {
            let mid = (low + high) / 2
            if lines[mid].time <= position {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return result
    }
}
