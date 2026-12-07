import AppKit
import Combine

/// The menu-bar status item: a waveform icon with a menu for the player,
/// settings, update checks, and quitting. Also shows the current track.
final class MenuBarController {
    static let shared = MenuBarController()

    private var statusItem: NSStatusItem?
    private var trackMenuItem: NSMenuItem?
    private var cancellables = Set<AnyCancellable>()

    private init() {}

    func setup() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let icon = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Lumina")
            icon?.isTemplate = true
            button.image = icon
            button.toolTip = "Lumina"
        }

        let menu = NSMenu()
        let trackItem = NSMenuItem(title: "Nothing playing", action: nil, keyEquivalent: "")
        trackItem.isEnabled = false
        trackMenuItem = trackItem
        menu.addItem(trackItem)
        menu.addItem(.separator())

        let showPlayer = NSMenuItem(title: "Show Player", action: #selector(showPlayer), keyEquivalent: "p")
        showPlayer.target = self
        menu.addItem(showPlayer)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Lumina", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item

        // Keep the menu's track line in step with what is playing.
        TrackPoller.shared.$track
            .receive(on: RunLoop.main)
            .sink { [weak self] track in
                self?.trackMenuItem?.title = track.player == .none
                    ? "Nothing playing"
                    : "♪  \(track.title) — \(track.artist)"
            }
            .store(in: &cancellables)
    }

    @objc private func showPlayer() {
        NowPlayingWindowController.shared.show()
    }

    @objc private func openSettings() {
        SettingsWindowController.show()
    }

    @objc private func checkForUpdates() {
        UpdateChecker.shared.check(showUpToDateAlert: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
