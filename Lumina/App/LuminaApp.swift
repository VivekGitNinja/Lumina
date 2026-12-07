import SwiftUI

/// Lumina — a free, open-source macOS app that wraps your screen edges in a
/// soft glow coloured by the album art of whatever is playing, with a
/// floating now-playing window, synced lyrics, and Music Sync.
/// Written from scratch in Swift (AppKit + SwiftUI). Not affiliated with Lumn.
@main
struct LuminaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(SettingsStore.shared)
        }
    }
}
