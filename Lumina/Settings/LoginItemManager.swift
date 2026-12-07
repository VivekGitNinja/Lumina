import Foundation
import ServiceManagement

/// Launch-at-login via the modern SMAppService API (macOS 13+).
/// Idempotent: registering an already-registered app (or unregistering one
/// that is not registered) is a no-op instead of an error.
enum LoginItemManager {
    @available(macOS 13, *)
    static func isEnabled() -> Bool {
        SMAppService.mainApp.status == .enabled
    }

    @available(macOS 13, *)
    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                guard SMAppService.mainApp.status != .enabled else { return }
                try SMAppService.mainApp.register()
            } else {
                guard SMAppService.mainApp.status == .enabled else { return }
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Lumina: launch-at-login failed: \(error)")
        }
    }
}
