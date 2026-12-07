import AppKit

/// Extracts the two strongest (most saturated, most frequent) colours from an image.
/// Used to colour the edge glow from the current track's album art.
/// Pure AppKit/CoreGraphics — no third-party code.
enum DominantColorExtractor {
    /// Returns up to two dominant colours, brightest first.
    /// Falls back to a warm orange / violet pair when the image has no usable colour.
    static func extract(from image: NSImage) -> (primary: NSColor, secondary: NSColor) {
        let fallback: (NSColor, NSColor) = (.systemOrange, .systemPurple)
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return fallback
        }

        // Downscale to a small grid so the histogram stays cheap.
        let size = 48
        guard let context = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return fallback }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))
        guard let data = context.data else { return fallback }

        // Histogram over quantised RGB buckets (4 bits per channel).
        // For each bucket we keep a count and a running sum so we can average the real pixels.
        struct Bucket {
            var count = 0
            var r: CGFloat = 0
            var g: CGFloat = 0
            var b: CGFloat = 0
        }
        var buckets: [Int: Bucket] = [:]
        let pixels = data.bindMemory(to: UInt8.self, capacity: size * size * 4)
        for i in 0 ..< (size * size) {
            let offset = i * 4
            let r = CGFloat(pixels[offset]) / 255
            let g = CGFloat(pixels[offset + 1]) / 255
            let b = CGFloat(pixels[offset + 2]) / 255
            let a = CGFloat(pixels[offset + 3]) / 255
            guard a > 0.5 else { continue }
            // Skip near-black, near-white and near-grey pixels — they make dull glows.
            let maxV = max(r, g, b)
            let minV = min(r, g, b)
            guard maxV > 0.12, maxV - minV > 0.08 else { continue }
            let key = (Int(r * 15) << 8) | (Int(g * 15) << 4) | Int(b * 15)
            var bucket = buckets[key] ?? Bucket()
            bucket.count += 1
            bucket.r += r
            bucket.g += g
            bucket.b += b
            buckets[key] = bucket
        }
        guard !buckets.isEmpty else { return fallback }

        // Rank buckets by count, then prefer saturated ones.
        let ranked = buckets.values.sorted { a, b in
            let satA = bucketSaturation(a)
            let satB = bucketSaturation(b)
            if a.count != b.count { return a.count > b.count }
            return satA > satB
        }

        func averageColor(_ bucket: Bucket) -> NSColor {
            let n = CGFloat(max(bucket.count, 1))
            return NSColor(red: bucket.r / n, green: bucket.g / n, blue: bucket.b / n, alpha: 1)
        }

        let primary = averageColor(ranked[0])
        // The secondary colour is the strongest bucket that is clearly different from the primary.
        var secondary = fallback.1
        for bucket in ranked.dropFirst() {
            let candidate = averageColor(bucket)
            if colorDistance(candidate, primary) > 0.25 {
                secondary = candidate
                break
            }
        }
        return (primary, secondary)
    }

    private static func bucketSaturation(_ bucket: Bucket) -> CGFloat {
        let n = CGFloat(max(bucket.count, 1))
        let r = bucket.r / n, g = bucket.g / n, b = bucket.b / n
        let maxV = max(r, g, b)
        guard maxV > 0 else { return 0 }
        return (maxV - min(r, g, b)) / maxV
    }

    /// Euclidean distance in RGB space, 0...~1.73.
    private static func colorDistance(_ a: NSColor, _ b: NSColor) -> CGFloat {
        let ca = a.rgbComponents, cb = b.rgbComponents
        let dr = ca.r - cb.r, dg = ca.g - cb.g, db = ca.b - cb.b
        return sqrt(dr * dr + dg * dg + db * db)
    }
}
