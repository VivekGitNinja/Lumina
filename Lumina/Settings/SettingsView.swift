import SwiftUI
import AppKit

/// The settings panel — every field from the Lumn-style settings screen,
/// plus per-display toggles, launch-at-login and update checking.
struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var displays: [(id: String, name: String, detail: String)] = []

    var body: some View {
        Form {
            Section("Glow") {
                Picker("Gradient", selection: $settings.gradientMode) {
                    ForEach(GradientMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Animation", selection: $settings.animationMode) {
                    ForEach(AnimationMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }

                Toggle("Notch compatibility", isOn: $settings.notchCompatibility)
                    .help("Keep the glow clear of the MacBook camera notch.")

                HStack {
                    Text("Thickness")
                    Slider(value: $settings.thickness, in: 1...24, step: 1)
                    Text("\(Int(settings.thickness)) pt")
                        .frame(width: 44, alignment: .trailing)
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text("Glow")
                    Slider(value: $settings.glow, in: 0...1, step: 0.05)
                    Text(String(format: "%.0f%%", settings.glow * 100))
                        .frame(width: 44, alignment: .trailing)
                        .foregroundColor(.secondary)
                }
            }

            Section("Colours") {
                Toggle("Override album color", isOn: $settings.overrideAlbumColor)
                    .help("Use your own colours for the glow instead of the album art.")
                if settings.overrideAlbumColor {
                    ColorPicker("Primary", selection: colorBinding(for: \.primaryColorHex))
                    ColorPicker("Secondary", selection: colorBinding(for: \.secondaryColorHex))
                }
            }

            Section("Displays") {
                ForEach(displays, id: \.id) { display in
                    Toggle(display.name, isOn: displayBinding(for: display.id))
                        .help(display.detail)
                }
                Picker("Now-playing window", selection: $settings.nowPlayingDisplayID) {
                    Text("Main display").tag("")
                    ForEach(displays, id: \.id) { display in
                        Text(display.name).tag(display.id)
                    }
                }
            }

            Section("Player") {
                Toggle("Lock screen player", isOn: $settings.lockScreenPlayer)
                    .help("Raise the player above full-screen apps.")
                Toggle("Show in Dock", isOn: $settings.showInDock)
                    .help("When off, Lumina lives only in the menu bar.")
                Toggle("Launch at login", isOn: $settings.launchAtLogin)
                    .onChange(of: settings.launchAtLogin) { enabled in
                        if #available(macOS 13, *) {
                            LoginItemManager.setEnabled(enabled)
                        }
                    }
            }

            Section("Updates") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text(versionString)
                        .foregroundColor(.secondary)
                }
                Toggle("Check automatically", isOn: $settings.checkAutomatically)
                Button("Check for Updates…") {
                    UpdateChecker.shared.check(showUpToDateAlert: true)
                }
            }

            Section {
                Button("Quit Lumina", role: .destructive) {
                    NSApp.terminate(nil)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .onAppear {
            refreshDisplays()
            if #available(macOS 13, *) {
                // Keep the toggle honest if login-item state changed outside the app.
                let actual = LoginItemManager.isEnabled()
                if actual != settings.launchAtLogin {
                    settings.launchAtLogin = actual
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
        ) { _ in
            refreshDisplays()
        }
    }

    // MARK: - Helpers

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    private func refreshDisplays() {
        displays = NSScreen.screens.map { screen in
            let id = GlowOverlayManager.displayIdentifier(for: screen)
            let size = screen.frame.size
            return (
                id: id,
                name: screen.localizedName,
                detail: "\(Int(size.width)) × \(Int(size.height))"
            )
        }
    }

    private func displayBinding(for id: String) -> Binding<Bool> {
        Binding(
            get: { settings.isDisplayEnabled(id) },
            set: { settings.setDisplayEnabled($0, for: id) }
        )
    }

    private func colorBinding(for keyPath: WritableKeyPath<SettingsStore, String>) -> Binding<Color> {
        Binding(
            get: { Color(hex: settings[keyPath: keyPath]) ?? .orange },
            set: { settings[keyPath: keyPath] = NSColor($0).hexString }
        )
    }
}
