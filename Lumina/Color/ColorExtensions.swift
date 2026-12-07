import AppKit
import SwiftUI

extension NSColor {
    /// Initialise from a hex string like "#FF6B35" or "FF6B35".
    convenience init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6 || cleaned.count == 8 else { return nil }
        var value: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&value) else { return nil }
        let r, g, b, a: CGFloat
        if cleaned.count == 6 {
            r = CGFloat((value >> 16) & 0xFF) / 255
            g = CGFloat((value >> 8) & 0xFF) / 255
            b = CGFloat(value & 0xFF) / 255
            a = 1
        } else {
            a = CGFloat((value >> 24) & 0xFF) / 255
            r = CGFloat((value >> 16) & 0xFF) / 255
            g = CGFloat((value >> 8) & 0xFF) / 255
            b = CGFloat(value & 0xFF) / 255
        }
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    /// "#RRGGBB" representation (alpha is dropped).
    var hexString: String {
        guard let rgb = usingColorSpace(.sRGB) else { return "#000000" }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        rgb.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    /// The colour's components in sRGB, each 0...1.
    var rgbComponents: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        guard let rgb = usingColorSpace(.sRGB) else { return (0, 0, 0, 1) }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        rgb.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }

    /// Relative luminance (0 = black, 1 = white), used to keep glow colours visible on dark screens.
    var luminance: CGFloat {
        let c = rgbComponents
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    /// Saturation in HSV, 0...1.
    var saturation: CGFloat {
        let c = rgbComponents
        let maxV = max(c.r, c.g, c.b)
        let minV = min(c.r, c.g, c.b)
        guard maxV > 0 else { return 0 }
        return (maxV - minV) / maxV
    }
}

extension Color {
    /// Initialise from a hex string like "#FF6B35".
    init?(hex: String) {
        guard let nsColor = NSColor(hex: hex) else { return nil }
        self.init(nsColor: nsColor)
    }
}
