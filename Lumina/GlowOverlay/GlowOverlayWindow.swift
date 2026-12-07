import AppKit

/// A full-screen, borderless, click-through window that hosts one GlowOverlayView.
/// It never becomes key, never steals focus, and never intercepts mouse input.
final class GlowOverlayWindow: NSWindow {
    let glowView: GlowOverlayView

    init(screen: NSScreen) {
        glowView = GlowOverlayView(frame: screen.frame)
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hasShadow = false
        isReleasedWhenClosed = false
        isMovable = false
        contentView = glowView
        glowView.safeAreaInsets = screen.safeAreaInsets
    }

    func updateFrame(for screen: NSScreen) {
        setFrame(screen.frame, display: true)
        glowView.safeAreaInsets = screen.safeAreaInsets
        glowView.frame = NSRect(origin: .zero, size: screen.frame.size)
    }
}
