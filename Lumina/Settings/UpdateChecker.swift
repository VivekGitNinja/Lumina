import AppKit
import Foundation

/// Checks GitHub Releases for a newer Lumina version.
/// No Sparkle, no third-party code — one URLSession GET to the GitHub API.
final class UpdateChecker {
    static let shared = UpdateChecker()

    private let releasesURL = URL(string: "https://api.github.com/repos/VivekGitNinja/Lumina/releases/latest")!
    private let releasesPageURL = URL(string: "https://github.com/VivekGitNinja/Lumina/releases/latest")!

    private init() {}

    /// - Parameter showUpToDateAlert: when true, shows an alert even when no update exists.
    func check(showUpToDateAlert: Bool = false) {
        URLSession.shared.dataTask(with: releasesURL) { [weak self] data, response, _ in
            guard let self,
                  let data,
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                return
            }
            let latest = tag.trimmingCharacters(in: CharacterSet(charactersIn: "v"))
            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
            DispatchQueue.main.async {
                if Self.isNewer(latest, than: current) {
                    self.showUpdateAlert(version: latest)
                } else if showUpToDateAlert {
                    self.showUpToDateAlert(version: current)
                }
            }
        }.resume()
    }

    /// Semantic version comparison ("1.2.0" > "1.0.0").
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.split(separator: ".").compactMap { Int($0) }
        let b = current.split(separator: ".").compactMap { Int($0) }
        for i in 0 ..< max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private func showUpdateAlert(version: String) {
        let alert = NSAlert()
        alert.messageText = "A new version of Lumina is available"
        alert.informativeText = "Lumina \(version) is available on GitHub. You are running \(currentVersion())."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Download")
        alert.addButton(withTitle: "Later")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(releasesPageURL)
        }
    }

    private func showUpToDateAlert(version: String) {
        let alert = NSAlert()
        alert.messageText = "You're up to date"
        alert.informativeText = "Lumina \(version) is the latest version."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func currentVersion() -> String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
}
