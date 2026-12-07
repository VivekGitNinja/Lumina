import SwiftUI

/// Synced lyrics for the current track, from LRCLIB.
/// Highlights the line being sung and auto-scrolls to it.
struct LyricsView: View {
    @ObservedObject private var poller = TrackPoller.shared

    private var currentIndex: Int? {
        guard let lyrics = poller.lyrics else { return nil }
        return LyricsParser.currentLineIndex(in: lyrics.syncedLines, at: poller.track.position)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Lyrics")
                    .font(.headline)
                Spacer()
                Text(poller.track.title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .padding(12)
            Divider()
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        if let lyrics = poller.lyrics {
            if lyrics.instrumental {
                centeredMessage("Instrumental — no lyrics for this track.")
            } else if !lyrics.syncedLines.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(lyrics.syncedLines.enumerated()), id: \.element.id) { index, line in
                                Text(line.text)
                                    .font(currentIndex == index ? .title3.weight(.semibold) : .body)
                                    .foregroundColor(currentIndex == index ? .primary : .secondary)
                                    .id(line.id)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .animation(.easeInOut(duration: 0.25), value: currentIndex)
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: currentIndex) { _, index in
                        guard let index, index < lyrics.syncedLines.count else { return }
                        withAnimation {
                            proxy.scrollTo(lyrics.syncedLines[index].id, anchor: .center)
                        }
                    }
                }
            } else if let plain = lyrics.plainLyrics, !plain.isEmpty {
                ScrollView {
                    Text(plain)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
            } else {
                centeredMessage("No lyrics found for this track on LRCLIB.")
            }
        } else if poller.track.player == .none {
            centeredMessage("Play a song on Spotify or Apple Music to see its lyrics.")
        } else {
            centeredMessage("Loading lyrics…")
        }
    }

    private func centeredMessage(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text)
                .font(.callout)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
