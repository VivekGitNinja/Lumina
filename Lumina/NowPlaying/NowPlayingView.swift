import SwiftUI
import AppKit

/// The floating now-playing window: big album art, track title/artist,
/// progress bar, playback controls, and Lyrics / Settings buttons.
struct NowPlayingView: View {
    @ObservedObject private var poller = TrackPoller.shared
    @ObservedObject private var settings = SettingsStore.shared

    @State private var showingLyrics = false
    @State private var sliderPosition: Double?
    @State private var isScrubbing = false

    var onClose: () -> Void = {}
    var onOpenSettings: () -> Void = {}

    private var track: Track { poller.track }

    var body: some View {
        ZStack {
            // Dark glass background, faintly tinted by the glow colours.
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.5), radius: 24, x: 0, y: 8)

            VStack(spacing: 14) {
                HStack {
                    Text(track.player.label)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                    .help("Hide player")
                }

                albumArt
                    .frame(width: 240, height: 240)

                VStack(spacing: 2) {
                    Text(track.title)
                        .font(.headline)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                // Progress
                VStack(spacing: 4) {
                    Slider(
                        value: Binding(
                            get: { sliderPosition ?? track.position },
                            set: { sliderPosition = $0 }
                        ),
                        in: 0...max(track.duration, 1),
                        onEditingChanged: { editing in
                            isScrubbing = editing
                            if !editing, let value = sliderPosition {
                                poller.seek(to: value)
                                sliderPosition = nil
                            }
                        }
                    )
                    .controlSize(.small)
                    HStack {
                        Text(track.formattedPosition)
                        Spacer()
                        Text(track.formattedDuration)
                    }
                    .font(.caption2)
                    .foregroundColor(.secondary)
                }

                // Main controls
                HStack(spacing: 22) {
                    controlButton("shuffle", active: track.shuffle, action: poller.toggleShuffle)
                        .help("Shuffle")
                    controlButton("backward.fill", action: poller.previousTrack)
                        .keyboardShortcut(.leftArrow, modifiers: [])
                        .help("Previous")
                    Button(action: poller.playPause) {
                        Image(systemName: track.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26))
                            .foregroundColor(.primary)
                            .frame(width: 56, height: 56)
                            .background(Circle().fill(Color.white.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.space, modifiers: [])
                    .help(track.isPlaying ? "Pause" : "Play")
                    controlButton("forward.fill", action: poller.nextTrack)
                        .keyboardShortcut(.rightArrow, modifiers: [])
                        .help("Next")
                    controlButton(repeatIcon, active: track.repeatMode != .off, action: poller.cycleRepeat)
                        .help("Repeat: \(track.repeatMode.rawValue)")
                }

                // Secondary row: ±15s, Lyrics, Settings
                HStack(spacing: 10) {
                    Button(action: { poller.seekBy(seconds: -15) }) {
                        Label("15s", systemImage: "gobackward.15")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Back 15 seconds")

                    Button(action: { poller.seekBy(seconds: 15) }) {
                        Label("15s", systemImage: "goforward.15")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Forward 15 seconds")

                    Spacer()

                    Button(action: { showingLyrics.toggle() }) {
                        Label("Lyrics", systemImage: "text.quote")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .popover(isPresented: $showingLyrics, arrowEdge: .bottom) {
                        LyricsView()
                            .frame(width: 340, height: 380)
                    }

                    Button(action: onOpenSettings) {
                        Label("Settings", systemImage: "gearshape")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(18)
        }
        .frame(width: 360)
        .onChange(of: track.position) { _, _ in
            if !isScrubbing { sliderPosition = nil }
        }
    }

    private var repeatIcon: String {
        switch track.repeatMode {
        case .off: return "repeat"
        case .all: return "repeat"
        case .track: return "repeat.1"
        }
    }

    @ViewBuilder
    private var albumArt: some View {
        if let artwork = track.artwork {
            Image(nsImage: artwork)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 6)
        } else {
            RoundedRectangle(cornerRadius: 14)
                .fill(
                    LinearGradient(
                        colors: [Color(nsColor: settings.primaryNSColor), Color(nsColor: settings.secondaryNSColor)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 64))
                        .foregroundColor(.white.opacity(0.85))
                )
                .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 6)
        }
    }

    private func controlButton(_ systemName: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17))
                .foregroundColor(active ? .accentColor : .primary)
                .frame(width: 34, height: 34)
        }
        .buttonStyle(.plain)
    }
}
