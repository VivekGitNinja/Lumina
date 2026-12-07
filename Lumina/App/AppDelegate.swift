import AppKit
import Combine

/// App lifecycle: wires up the menu bar, the audio monitor, the track poller,
/// the glow overlays and the now-playing window at launch.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore.shared
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyDockPolicy()
        settings.$showInDock
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyDockPolicy() }
            .store(in: &cancellables)

        MenuBarController.shared.setup()
        _ = AudioLevelMonitor.shared
        TrackPoller.shared.start()
        GlowOverlayManager.shared.start()
        NowPlayingWindowController.shared.show()

        if settings.checkAutomatically {
            UpdateChecker.shared.check()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        TrackPoller.shared.stop()
        GlowOverlayManager.shared.stop()
        AudioLevelMonitor.shared.stop()
    }

    /// The app lives in the menu bar, so it must not quit when its windows close.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func applyDockPolicy() {
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }
}
