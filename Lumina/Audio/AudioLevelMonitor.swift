import Foundation
import CoreAudio
import Combine

/// Observes the Mac's system audio in real time and exposes a smoothed loudness
/// level plus a beat pulse, which drive the Music Sync glow animation.
///
/// How it works (public CoreAudio API, no driver, no kernel extension):
/// an IOProc is registered on the default output device. The system's mixer
/// writes the mixed output into the buffers before our proc is called, so
/// reading (never writing) those buffers gives us the audio that is actually
/// playing. This only works in a non-sandboxed app — Lumina ships without
/// an App Sandbox entitlement for exactly this reason.
///
/// If the tap ever yields silence (unsupported device, permissions, etc.),
/// `level` simply stays at 0 and the glow falls back to its Idle animation.
final class AudioLevelMonitor: ObservableObject {
    static let shared = AudioLevelMonitor()

    /// Smoothed loudness, 0...1. Updated on the main thread at ~30 Hz.
    @Published private(set) var level: Double = 0
    /// Beat pulse, 0...1. 1 on a detected onset, decaying after.
    @Published private(set) var pulse: Double = 0

    private var deviceID: AudioDeviceID = kAudioObjectUnknown
    private var ioProcID: AudioDeviceIOProcID?
    private var streamFormat = AudioStreamBasicDescription()
    private var isFloatFormat = true
    private var isRunning = false

    /// Latest raw RMS written by the real-time IOProc (plain storage; a torn
    /// read of one sample is harmless for a glow level).
    private var latestRMS: Double = 0
    private let beatDetector = BeatDetector()
    private var publishTimer: Timer?
    private var smoothedLevel: Double = 0

    private init() {
        start()
        publishTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.publishTick()
        }
        // Re-attach when the user switches output device (headphones, speakers, AirPlay...).
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let context = Unmanaged.passUnretained(self).toOpaque()
        AudioObjectAddPropertyListener(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            { _, _, _, clientData in
                guard let clientData else { return noErr }
                let monitor = Unmanaged<AudioLevelMonitor>.fromOpaque(clientData).takeUnretainedValue()
                DispatchQueue.main.async { monitor.restart() }
                return noErr
            },
            context
        )
    }

    deinit {
        stop()
        publishTimer?.invalidate()
    }

    // MARK: - Public control

    func start() {
        guard !isRunning else { return }
        guard fetchDefaultOutputDevice() else { return }
        guard fetchStreamFormat() else { return }

        let context = Unmanaged.passUnretained(self).toOpaque()
        var procID: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcID(deviceID, ioProc, context, &procID)
        guard status == noErr, let procID else { return }
        let startStatus = AudioDeviceStart(deviceID, procID)
        guard startStatus == noErr else {
            AudioDeviceDestroyIOProcID(deviceID, procID)
            return
        }
        ioProcID = procID
        isRunning = true
    }

    func stop() {
        guard isRunning, let procID = ioProcID else { return }
        AudioDeviceStop(deviceID, procID)
        AudioDeviceDestroyIOProcID(deviceID, procID)
        ioProcID = nil
        isRunning = false
    }

    func restart() {
        stop()
        beatDetector.reset()
        start()
    }

    // MARK: - Main-thread publishing

    private func publishTick() {
        let raw = latestRMS
        // Fast attack, slow release so the glow feels responsive but not jittery.
        if raw > smoothedLevel {
            smoothedLevel = raw
        } else {
            smoothedLevel += (raw - smoothedLevel) * 0.12
        }
        let now = Date().timeIntervalSinceReferenceDate
        let newPulse = beatDetector.process(rms: raw, now: now)
        // Only publish when something changed enough to matter.
        if abs(smoothedLevel - level) > 0.004 || abs(newPulse - pulse) > 0.01 {
            level = min(max(smoothedLevel, 0), 1)
            pulse = newPulse
        }
    }

    // MARK: - Device setup

    private func fetchDefaultOutputDevice() -> Bool {
        var deviceID: AudioDeviceID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0, nil, &size, &deviceID
        )
        guard status == noErr, deviceID != kAudioObjectUnknown else { return false }
        self.deviceID = deviceID
        return true
    }

    private func fetchStreamFormat() -> Bool {
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamFormat,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &format)
        guard status == noErr, format.mChannelsPerFrame > 0 else { return false }
        streamFormat = format
        isFloatFormat = (format.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        return true
    }

    // MARK: - Real-time IOProc

    /// Reads (never writes) the output mix and records its RMS.
    /// Runs on a CoreAudio real-time thread: keep it allocation-free and fast.
    private let ioProc: AudioDeviceIOProc = { _, _, _, _, _, outOutputData, _, inClientData in
        guard let inClientData else { return noErr }
        let monitor = Unmanaged<AudioLevelMonitor>.fromOpaque(inClientData).takeUnretainedValue()
        // For an output device the mix lives in outOutputData.
        let buffers = UnsafeMutableAudioBufferListPointer(outOutputData)
        var sumSquares: Double = 0
        var sampleCount = 0
        let channelCount = Int(monitor.streamFormat.mChannelsPerFrame)
        for buffer in buffers {
            let bytesPerSample = monitor.isFloatFormat ? 4 : 2
            let frames = Int(buffer.mDataByteSize) / bytesPerSample / max(channelCount, 1)
            guard frames > 0, let data = buffer.mData else { continue }
            if monitor.isFloatFormat {
                let samples = data.bindMemory(to: Float.self, capacity: frames * channelCount)
                for i in 0 ..< (frames * channelCount) {
                    let s = Double(samples[i])
                    sumSquares += s * s
                }
                sampleCount += frames * channelCount
            } else {
                let samples = data.bindMemory(to: Int16.self, capacity: frames * channelCount)
                for i in 0 ..< (frames * channelCount) {
                    let s = Double(samples[i]) / 32768
                    sumSquares += s * s
                }
                sampleCount += frames * channelCount
            }
        }
        if sampleCount > 0 {
            let rms = sqrt(sumSquares / Double(sampleCount))
            // Normalise: typical music RMS sits around 0.05...0.4; map to 0...1.
            monitor.latestRMS = min(max(rms * 2.5, 0), 1)
        }
        return noErr
    }
}
