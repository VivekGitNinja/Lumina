import AppKit
import Combine

/// Owns one GlowOverlayWindow per enabled display and drives them at 30 fps:
/// colours from the current track's album art (or the custom override colours),
/// energy/pulse from the audio monitor, and every setting from SettingsStore.
final class GlowOverlayManager {
    static let shared = GlowOverlayManager()

    private let settings = SettingsStore.shared
    private let audio = AudioLevelMonitor.shared
    private let poller = TrackPoller.shared

    /// Keyed by the display's CGDirectDisplayID string.
    private var windows: [String: GlowOverlayWindow] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var tickTimer: Timer?
    private var lastArtworkTrackID: String?
    private var currentColors: (primary: NSColor, secondary: NSColor) = (.systemOrange, .systemPurple)

    private init() {}

    func start() {
        rebuildOverlays()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(rebuildOverlays),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // Rebuild when the per-display toggles change.
        settings.$displayEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.rebuildOverlays() }
            .store(in: &cancellables)

        // Re-extract glow colours when the current track's artwork arrives.
        poller.$track
            .receive(on: RunLoop.main)
            .sink { [weak self] track in self?.trackDidChange(track) }
            .store(in: &cancellables)

        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        NotificationCenter.default.removeObserver(self)
        cancellables.removeAll()
        for window in windows.values { window.orderOut(nil) }
        windows.removeAll()
    }

    // MARK: - Overlays

    @objc private func rebuildOverlays() {
        var seen: Set<String> = []
        for screen in NSScreen.screens {
            let id = displayIdentifier(for: screen)
            seen.insert(id)
            guard settings.isDisplayEnabled(id) else {
                windows[id]?.orderOut(nil)
                windows.removeValue(forKey: id)
                continue
            }
            if let window = windows[id] {
                window.updateFrame(for: screen)
            } else {
                let window = GlowOverlayWindow(screen: screen)
                windows[id] = window
                window.orderFrontRegardless()
            }
        }
        // Drop windows for displays that went away.
        for id in windows.keys where !seen.contains(id) {
            windows[id]?.orderOut(nil)
            windows.removeValue(forKey: id)
        }
    }

    /// Stable identifier for a display (its CGDirectDisplayID as a string).
    static func displayIdentifier(for screen: NSScreen) -> String {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        if let number = screen.deviceDescription[key] as? NSNumber {
            return "\(number.uint32Value)"
        }
        return screen.localizedName
    }

    private func displayIdentifier(for screen: NSScreen) -> String {
        Self.displayIdentifier(for: screen)
    }

    // MARK: - Colours

    /// Extracts glow colours from the current track's artwork, the moment it
    /// becomes available. Tracks are published first without artwork (it loads
    /// async), so we key on the artwork's track id, not the track id itself.
    private func trackDidChange(_ track: Track) {
        guard let artwork = track.artwork, track.id != lastArtworkTrackID else {
            if track.player == .none {
                currentColors = (.systemOrange, .systemPurple)
                lastArtworkTrackID = nil
            }
            return
        }
        lastArtworkTrackID = track.id
        currentColors = DominantColorExtractor.extract(from: artwork)
    }

    // MARK: - 30 fps tick

    private func tick() {
        let settings = settings
        let primary: NSColor
        let secondary: NSColor
        if settings.overrideAlbumColor {
            primary = settings.primaryNSColor
            secondary = settings.secondaryNSColor
        } else {
            primary = currentColors.primary
            secondary = currentColors.secondary
        }
        let energy = CGFloat(audio.level)
        let pulse = CGFloat(audio.pulse)
        for window in windows.values {
            let view = window.glowView
            view.primaryColor = primary
            view.secondaryColor = secondary
            view.gradientMode = settings.gradientMode
            view.thickness = CGFloat(settings.thickness)
            view.glow = CGFloat(settings.glow)
            view.animationMode = settings.animationMode
            view.notchCompatibility = settings.notchCompatibility
            view.energy = energy
            view.pulse = pulse
            view.needsDisplay = true
        }
    }
}
