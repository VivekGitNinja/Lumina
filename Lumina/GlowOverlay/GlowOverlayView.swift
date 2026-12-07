import AppKit

/// Draws the soft coloured glow around the edges of one display.
/// The glow is a gradient stroked rounded-rect plus a blurred shadow halo,
/// modulated by the live audio energy in Music Sync mode.
/// Notch-aware: when `notchCompatibility` is on, the glow rect is inset by the
/// screen's safe-area insets so it never disappears under the MacBook notch.
final class GlowOverlayView: NSView {
    var primaryColor: NSColor = .systemOrange
    var secondaryColor: NSColor = .systemPurple
    var gradientMode: GradientMode = .twoColors
    var thickness: CGFloat = 6
    var glow: CGFloat = 0.7
    var animationMode: AnimationMode = .musicSync
    var notchCompatibility: Bool = true
    /// Safe-area insets of the display this view covers (top inset = notch).
    var safeAreaInsets: NSEdgeInsets = NSEdgeInsetsZero
    /// Live loudness 0...1 from the audio monitor.
    var energy: CGFloat = 0
    /// Beat pulse 0...1 from the beat detector.
    var pulse: CGFloat = 0

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard animationMode != .none else { return }
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        let now = CACurrentMediaTime()
        let idlePhase = sin(now * 1.1)

        // Effective thickness / alpha per animation mode.
        var effectiveThickness = thickness
        var alpha: CGFloat = 0.85
        switch animationMode {
        case .musicSync:
            effectiveThickness = thickness * (1 + energy * 0.5 + pulse * 0.4)
            alpha = 0.55 + 0.45 * energy
        case .idle:
            effectiveThickness = thickness * (1 + 0.08 * idlePhase)
            alpha = 0.65 + 0.2 * idlePhase
        case .default:
            break
        case .none:
            return
        }

        // Glow rect: inset so the stroke + blur are not clipped at the window edge.
        let blur = glow * 36 + 4
        var rect = bounds.insetBy(dx: effectiveThickness / 2 + blur + 2, dy: effectiveThickness / 2 + blur + 2)
        if notchCompatibility {
            rect.origin.y += safeAreaInsets.top
            rect.size.height -= safeAreaInsets.top
            rect.origin.x += safeAreaInsets.left
            rect.size.width -= (safeAreaInsets.left + safeAreaInsets.right)
            rect.size.height -= safeAreaInsets.bottom
        }
        guard rect.width > 0, rect.height > 0 else { return }

        let path = NSBezierPath(roundedRect: rect, xRadius: 18, yRadius: 18)
        let cgPath = path.cgPath

        // 1) Soft halo: stroke the path with a big blurred shadow behind it.
        ctx.saveGState()
        ctx.setAlpha(alpha)
        ctx.setShadow(offset: .zero, blur: blur, color: primaryColor.cgColor)
        ctx.addPath(cgPath)
        ctx.setStrokeColor(primaryColor.cgColor)
        ctx.setLineWidth(effectiveThickness)
        ctx.strokePath()
        ctx.restoreGState()

        // 2) Crisp gradient core: clip to the stroked path and fill with a diagonal gradient.
        ctx.saveGState()
        ctx.setAlpha(alpha)
        ctx.addPath(cgPath)
        ctx.setLineWidth(effectiveThickness)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        let startColor = primaryColor.cgColor
        let endColor = gradientMode == .twoColors ? secondaryColor.cgColor : primaryColor.cgColor
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [startColor, endColor] as CFArray,
            locations: [0, 1]
        ) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: rect.minX, y: rect.minY),
                end: CGPoint(x: rect.maxX, y: rect.maxY),
                options: []
            )
        }
        ctx.restoreGState()
    }
}
