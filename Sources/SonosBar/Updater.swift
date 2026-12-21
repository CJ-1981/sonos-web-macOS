import AppKit
import Foundation

final class Updater {
    static let shared = Updater()

    private let repoOwner = "CJ-1981"
    private let repoName = "sonos-web-macOS"
    private var isChecking = false

    private var latestReleaseURL: URL {
        URL(string: "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest")!
    }

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    func checkForUpdates(userInitiated: Bool) {
        guard !isChecking else { return }
        isChecking = true

        Task {
            defer {
                Task { @MainActor in
                    self.isChecking = false
                }
            }

            do {
                let release = try await fetchLatestRelease()
                let latestVersion = release.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))

                await MainActor.run {
                    if Self.isVersion(latestVersion, newerThan: self.currentVersion) {
                        self.presentUpdateAvailableAlert(release: release, latestVersion: latestVersion)
                    } else if userInitiated {
                        self.presentInfoAlert(
                            title: "You're up to date",
                            message: "SonosBar \(self.currentVersion) is the latest version."
                        )
                    }
                }
            } catch {
                if userInitiated {
                    await MainActor.run {
                        self.presentInfoAlert(
                            title: "Could not check for updates",
                            message: error.localizedDescription,
                            style: .warning
                        )
                    }
                }
            }
        }
    }

    private func fetchLatestRelease() async throws -> GitHubRelease {
        var request = URLRequest(url: latestReleaseURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("SonosBar/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw UpdaterError.invalidResponse
        }
        guard http.statusCode == 200 else {
            if http.statusCode == 404 {
                throw UpdaterError.noReleasesFound
            }
            throw UpdaterError.httpError(http.statusCode)
        }

        return try JSONDecoder().decode(GitHubRelease.self, from: data)
    }

    @MainActor
    private func presentUpdateAvailableAlert(release: GitHubRelease, latestVersion: String) {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "SonosBar \(latestVersion) is available"
        let notes = release.body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let preview = notes.count > 400 ? String(notes.prefix(400)) + "…" : notes
        var detail = "You currently have version \(currentVersion)."
        if !preview.isEmpty {
            detail += "\n\n\(preview)"
        }
        alert.informativeText = detail
        alert.alertStyle = .informational

        let zipAsset = release.assets.first { $0.name.lowercased().hasSuffix(".zip") }
        if zipAsset != nil {
            alert.addButton(withTitle: "Install & Restart")
            alert.addButton(withTitle: "View Release")
            alert.addButton(withTitle: "Later")
        } else {
            alert.addButton(withTitle: "Open Release Page")
            alert.addButton(withTitle: "Later")
        }

        let response = alert.runModal()
        if let zipAsset, response == .alertFirstButtonReturn {
            downloadAndInstall(asset: zipAsset, releasePageURL: release.htmlURL)
        } else if (zipAsset != nil && response == .alertSecondButtonReturn)
            || (zipAsset == nil && response == .alertFirstButtonReturn) {
            if let url = URL(string: release.htmlURL) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    @MainActor
    private func downloadAndInstall(asset: GitHubRelease.Asset, releasePageURL: String) {
        guard let downloadURL = URL(string: asset.browserDownloadURL) else {
            presentInfoAlert(title: "Invalid download URL", message: asset.browserDownloadURL, style: .warning)
            return
        }

        let appURL = Bundle.main.bundleURL
        let parentDir = appURL.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parentDir.path) else {
            let alert = NSAlert()
            alert.messageText = "Cannot replace SonosBar.app automatically"
            alert.informativeText = "Location is not writable:\n\(appURL.path)\n\nPlease download and replace it manually."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "Open Release Page")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn, let url = URL(string: releasePageURL) {
                NSWorkspace.shared.open(url)
            }
            return
        }

        Task {
            do {
                let tempDir = FileManager.default.temporaryDirectory
                    .appendingPathComponent("SonosBarUpdate-\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

                let (downloadedFile, response) = try await URLSession.shared.download(from: downloadURL)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    throw UpdaterError.downloadFailed
                }

                let zipURL = tempDir.appendingPathComponent(asset.name)
                try FileManager.default.moveItem(at: downloadedFile, to: zipURL)

                let extractDir = tempDir.appendingPathComponent("extracted", isDirectory: true)
                try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)

                try Self.runProcess(
                    executable: "/usr/bin/ditto",
                    arguments: ["-x", "-k", zipURL.path, extractDir.path]
                )

                guard let newAppURL = Self.findAppBundle(in: extractDir) else {
                    throw UpdaterError.appBundleNotFound
                }

                // Clear quarantine attribute if present so macOS doesn't block relaunch
                _ = try? Self.runProcess(
                    executable: "/usr/bin/xattr",
                    arguments: ["-dr", "com.apple.quarantine", newAppURL.path]
                )

                let pid = ProcessInfo.processInfo.processIdentifier
                let script = """
                while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done
                rm -rf "\(appURL.path)"
                ditto "\(newAppURL.path)" "\(appURL.path)"
                open "\(appURL.path)"
                rm -rf "\(tempDir.path)"
                """

                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/sh")
                process.arguments = ["-c", script]
                try process.run()

                await MainActor.run {
                    NSApp.terminate(nil)
                }
            } catch {
                await MainActor.run {
                    self.presentInfoAlert(
                        title: "Update failed",
                        message: "\(error.localizedDescription)\n\nYou can also download the release manually from GitHub.",
                        style: .warning
                    )
                }
            }
        }
    }

    @MainActor
    private func presentInfoAlert(title: String, message: String, style: NSAlert.Style = .informational) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = style
        alert.runModal()
    }

    private static func runProcess(executable: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw UpdaterError.processFailed(executable, process.terminationStatus)
        }
    }

    private static func findAppBundle(in directory: URL) -> URL? {
        let fm = FileManager.default
        if let contents = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            if let match = contents.first(where: { $0.pathExtension == "app" }) {
                return match
            }
            for item in contents {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: item.path, isDirectory: &isDir), isDir.boolValue {
                    if let nested = findAppBundle(in: item) {
                        return nested
                    }
                }
            }
        }
        return nil
    }

    static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        let a = candidate.split(separator: ".").map { Int($0) ?? 0 }
        let b = current.split(separator: ".").map { Int($0) ?? 0 }
        let maxCount = max(a.count, b.count)
        for i in 0..<maxCount {
            let av = i < a.count ? a[i] : 0
            let bv = i < b.count ? b[i] : 0
            if av != bv {
                return av > bv
            }
        }
        return false
    }
}

private struct GitHubRelease: Decodable, Sendable {
    let tagName: String
    let htmlURL: String
    let body: String?
    let assets: [Asset]

    struct Asset: Decodable, Sendable {
        let name: String
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case body
        case assets
    }
}

private enum UpdaterError: LocalizedError {
    case invalidResponse
    case noReleasesFound
    case httpError(Int)
    case downloadFailed
    case appBundleNotFound
    case processFailed(String, Int32)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from GitHub."
        case .noReleasesFound:
            return "No GitHub releases have been published yet."
        case .httpError(let code):
            return "GitHub API returned HTTP \(code)."
        case .downloadFailed:
            return "Failed to download the release archive."
        case .appBundleNotFound:
            return "Could not find SonosBar.app inside the downloaded archive."
        case .processFailed(let cmd, let status):
            return "\(cmd) exited with status \(status)."
        }
    }
}
