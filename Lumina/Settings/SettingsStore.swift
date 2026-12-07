import Foundation
import SwiftUI
import Combine

/// How many colours the edge glow gradient uses.
enum GradientMode: String, CaseIterable, Identifiable {
    case oneColor = "one"
    case twoColors = "two"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .oneColor: return "1 Color"
        case .twoColors: return "2 Colors"
        }
    }
}

/// How the edge glow animates.
enum AnimationMode: String, CaseIterable, Identifiable {
    case `default` = "default"
    case musicSync = "musicSync"
    case idle = "idle"
    case none = "none"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .default: return "Default"
        case .musicSync: return "Music Sync"
        case .idle: return "Idle"
        case .none: return "None"
        }
    }
}

/// The single source of truth for every user-facing setting in Lumina.
/// Values are persisted in UserDefaults so they survive restarts.
/// All settings mirror the fields shown in the Lumn-style settings panel.
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    private enum Keys {
        static let gradientMode = "lumina.gradientMode"
        static let animationMode = "lumina.animationMode"
        static let notchCompatibility = "lumina.notchCompatibility"
        static let thickness = "lumina.thickness"
        static let glow = "lumina.glow"
        static let overrideAlbumColor = "lumina.overrideAlbumColor"
        static let primaryColorHex = "lumina.primaryColorHex"
        static let secondaryColorHex = "lumina.secondaryColorHex"
        static let displayEnabled = "lumina.displayEnabled"
        static let nowPlayingDisplayID = "lumina.nowPlayingDisplayID"
        static let lockScreenPlayer = "lumina.lockScreenPlayer"
        static let showInDock = "lumina.showInDock"
        static let checkAutomatically = "lumina.checkAutomatically"
        static let launchAtLogin = "lumina.launchAtLogin"
    }

    private let defaults = UserDefaults.standard

    @Published var gradientMode: GradientMode {
        didSet { defaults.set(gradientMode.rawValue, forKey: Keys.gradientMode) }
    }
    @Published var animationMode: AnimationMode {
        didSet { defaults.set(animationMode.rawValue, forKey: Keys.animationMode) }
    }
    @Published var notchCompatibility: Bool {
        didSet { defaults.set(notchCompatibility, forKey: Keys.notchCompatibility) }
    }
    /// Edge glow line thickness in points (1...24).
    @Published var thickness: Double {
        didSet { defaults.set(thickness, forKey: Keys.thickness) }
    }
    /// Glow softness / intensity (0...1).
    @Published var glow: Double {
        didSet { defaults.set(glow, forKey: Keys.glow) }
    }
    /// When true, the glow uses the two custom colours below instead of the album art.
    @Published var overrideAlbumColor: Bool {
        didSet { defaults.set(overrideAlbumColor, forKey: Keys.overrideAlbumColor) }
    }
    @Published var primaryColorHex: String {
        didSet { defaults.set(primaryColorHex, forKey: Keys.primaryColorHex) }
    }
    @Published var secondaryColorHex: String {
        didSet { defaults.set(secondaryColorHex, forKey: Keys.secondaryColorHex) }
    }
    /// Per-display glow enablement, keyed by the display's UUID string.
    @Published var displayEnabled: [String: Bool] {
        didSet { defaults.set(displayEnabled, forKey: Keys.displayEnabled) }
    }
    /// Which display the now-playing window lives on ("" = main display).
    @Published var nowPlayingDisplayID: String {
        didSet { defaults.set(nowPlayingDisplayID, forKey: Keys.nowPlayingDisplayID) }
    }
    @Published var lockScreenPlayer: Bool {
        didSet { defaults.set(lockScreenPlayer, forKey: Keys.lockScreenPlayer) }
    }
    @Published var showInDock: Bool {
        didSet { defaults.set(showInDock, forKey: Keys.showInDock) }
    }
    @Published var checkAutomatically: Bool {
        didSet { defaults.set(checkAutomatically, forKey: Keys.checkAutomatically) }
    }
    @Published var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    var primaryColor: Color { Color(hex: primaryColorHex) ?? Color.orange }
    var secondaryColor: Color { Color(hex: secondaryColorHex) ?? Color.purple }
    var primaryNSColor: NSColor { NSColor(hex: primaryColorHex) ?? NSColor.systemOrange }
    var secondaryNSColor: NSColor { NSColor(hex: secondaryColorHex) ?? NSColor.systemPurple }

    private init() {
        let gradientRaw = defaults.string(forKey: Keys.gradientMode) ?? GradientMode.twoColors.rawValue
        gradientMode = GradientMode(rawValue: gradientRaw) ?? .twoColors
        let animationRaw = defaults.string(forKey: Keys.animationMode) ?? AnimationMode.musicSync.rawValue
        animationMode = AnimationMode(rawValue: animationRaw) ?? .musicSync
        notchCompatibility = defaults.object(forKey: Keys.notchCompatibility) as? Bool ?? true
        thickness = defaults.object(forKey: Keys.thickness) as? Double ?? 6
        glow = defaults.object(forKey: Keys.glow) as? Double ?? 0.7
        overrideAlbumColor = defaults.object(forKey: Keys.overrideAlbumColor) as? Bool ?? false
        primaryColorHex = defaults.string(forKey: Keys.primaryColorHex) ?? "#FF6B35"
        secondaryColorHex = defaults.string(forKey: Keys.secondaryColorHex) ?? "#7C3AED"
        displayEnabled = defaults.dictionary(forKey: Keys.displayEnabled) as? [String: Bool] ?? [:]
        nowPlayingDisplayID = defaults.string(forKey: Keys.nowPlayingDisplayID) ?? ""
        lockScreenPlayer = defaults.object(forKey: Keys.lockScreenPlayer) as? Bool ?? false
        showInDock = defaults.object(forKey: Keys.showInDock) as? Bool ?? true
        checkAutomatically = defaults.object(forKey: Keys.checkAutomatically) as? Bool ?? true
        launchAtLogin = defaults.object(forKey: Keys.launchAtLogin) as? Bool ?? false
    }

    /// Is the glow enabled on the display with this identifier?
    func isDisplayEnabled(_ identifier: String) -> Bool {
        displayEnabled[identifier] ?? true
    }

    func setDisplayEnabled(_ enabled: Bool, for identifier: String) {
        displayEnabled[identifier] = enabled
    }
}
