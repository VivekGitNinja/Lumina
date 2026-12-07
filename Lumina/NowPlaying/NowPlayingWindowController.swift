import AppKit
import SwiftUI
import Combine

/// Owns the floating now-playing window (a borderless NSWindow hosting the
/// SwiftUI NowPlayingView). Draggable by its background; hidden, not closed,
/// by the × button so it can be re-shown from the menu bar.
final class NowPlayingWindowController {
    static let shared = NowPlayingWindowController()

    private var window: NSWindow?
    private var cancellables = Set<AnyCancellable>()
    private let settings = SettingsStore.shared

    private init() {}

    func show() {
        if window == nil {
            buildWindow()
        }
        guard let window else { return }
        positionOnDisplay()
        applyWindowLevel()
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide() {
        window?.orderOut(nil)
    }

    func toggle() {
        if window?.isVisible == true {
            hide()
        } else {
            show()
        }
    }

    private func buildWindow() {
        let view = NowPlayingView(
            onClose: { [weak self] in self?.hide() },
            onOpenSettings: { SettingsWindowController.show() }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 360, height: 600)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 600),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        self.window = window

        // Keep the window level in step with the "Lock screen player" setting.
        settings.$lockScreenPlayer
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyWindowLevel() }
            .store(in: &cancellables)

        // Re-position when the user picks a different display in Settings.
        settings.$nowPlayingDisplayID
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.window?.isVisible == true else { return }
                self.positionOnDisplay()
            }
            .store(in: &cancellables)
    }

    private func applyWindowLevel() {
        // "Lock screen player" raises the window above full-screen apps.
        // (True lock-screen display is not possible with public macOS APIs.)
        window?.level = settings.lockScreenPlayer ? .screenSaver : .floating
    }

    private func positionOnDisplay() {
        guard let window else { return }
        let target: NSScreen?
        if settings.nowPlayingDisplayID.isEmpty {
            target = NSScreen.main
        } else {
            target = NSScreen.screens.first {
                GlowOverlayManager.displayIdentifier(for: $0) == settings.nowPlayingDisplayID
            } ?? NSScreen.main
        }
        guard let screen = target else { return }
        let size = window.frame.size
        let origin = NSPoint(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.midY - size.height / 2
        )
        window.setFrameOrigin(origin)
    }
}
