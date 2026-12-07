import Foundation

/// Simple energy-based onset (beat) detector.
/// Compares the current RMS level against a short running average;
/// a sharp rise is treated as a beat and produces a pulse that decays over ~250 ms.
final class BeatDetector {
    /// Current pulse strength, 0...1. Decays toward 0 when there is no beat.
    private(set) var pulse: Double = 0

    private var history: [Double] = []
    private let historySize = 24
    private var lastBeatTime: TimeInterval = 0
    private let minimumBeatInterval: TimeInterval = 0.12
    private let onsetFactor: Double = 1.6

    /// Feed one RMS sample (0...1). Call from the audio thread; cheap.
    /// - Returns: the pulse value after processing this sample.
    func process(rms: Double, now: TimeInterval) -> Double {
        history.append(rms)
        if history.count > historySize { history.removeFirst() }

        // Decay the previous pulse.
        pulse *= 0.88

        guard history.count >= 8 else { return pulse }
        let average = history.reduce(0, +) / Double(history.count)
        let isBeat = rms > average * onsetFactor
            && rms > 0.08
            && now - lastBeatTime > minimumBeatInterval
        if isBeat {
            lastBeatTime = now
            pulse = 1
        }
        return pulse
    }

    func reset() {
        history.removeAll()
        pulse = 0
        lastBeatTime = 0
    }
}
