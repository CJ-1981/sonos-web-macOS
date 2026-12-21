import AppKit
import ServiceManagement
import SwiftUI
import WebKit

@main
enum SonosBarMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var contextMenu: NSMenu!
    private var startAtLoginItem: NSMenuItem!
    private var wideModeItem: NSMenuItem!
    private var updateItem: NSMenuItem!

    private let wideModeKey = "isWideMode"

    private var isWideMode: Bool {
        get {
            if UserDefaults.standard.object(forKey: wideModeKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: wideModeKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: wideModeKey)
            updatePopoverSize(animated: true)
            wideModeItem?.state = newValue ? .on : .off
        }
    }

    private var currentPopoverSize: NSSize {
        isWideMode ? NSSize(width: 960, height: 700) : NSSize(width: 480, height: 640)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupPopover()
        setupContextMenu()
        setupStatusItem()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSizeToggleNotification),
            name: .toggleSonosSize,
            object: nil
        )

        Updater.shared.checkForUpdates(userInitiated: false)
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = currentPopoverSize

        let hostingController = NSHostingController(rootView: SonosPopoverView())
        popover.contentViewController = hostingController
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        let image = NSImage(systemSymbolName: "hifispeaker.fill", accessibilityDescription: "Sonos")
        image?.isTemplate = true
        button.image = image
        button.toolTip = "Sonos (Right-click for options)"
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func setupContextMenu() {
        contextMenu = NSMenu()
        contextMenu.delegate = self

        let headerItem = NSMenuItem(
            title: "SonosBar v\(Updater.shared.currentVersion)",
            action: nil,
            keyEquivalent: ""
        )
        headerItem.isEnabled = false
        contextMenu.addItem(headerItem)

        contextMenu.addItem(.separator())

        startAtLoginItem = NSMenuItem(
            title: "Start at Login",
            action: #selector(toggleStartAtLogin),
            keyEquivalent: ""
        )
        startAtLoginItem.target = self
        contextMenu.addItem(startAtLoginItem)

        contextMenu.addItem(.separator())

        wideModeItem = NSMenuItem(
            title: "Wide View",
            action: #selector(toggleWideModeFromMenu),
            keyEquivalent: ""
        )
        wideModeItem.target = self
        contextMenu.addItem(wideModeItem)

        let reloadItem = NSMenuItem(
            title: "Reload",
            action: #selector(reloadSonos),
            keyEquivalent: "r"
        )
        reloadItem.target = self
        contextMenu.addItem(reloadItem)

        updateItem = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        updateItem.target = self
        contextMenu.addItem(updateItem)

        let githubItem = NSMenuItem(
            title: "Open on GitHub",
            action: #selector(openGitHub),
            keyEquivalent: ""
        )
        githubItem.target = self
        contextMenu.addItem(githubItem)

        contextMenu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit SonosBar",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        contextMenu.addItem(quitItem)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        startAtLoginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        wideModeItem.state = isWideMode ? .on : .off
        if Updater.shared.isChecking {
            updateItem.title = "Checking for Updates…"
            updateItem.isEnabled = false
        } else {
            updateItem.title = "Check for Updates…"
            updateItem.isEnabled = true
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp
            || event?.modifierFlags.contains(.control) == true

        if isRightClick {
            if popover.isShown {
                popover.performClose(sender)
            }
            statusItem.menu = contextMenu
            sender.performClick(nil)
            statusItem.menu = nil
        } else {
            togglePopover(sender)
        }
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            updatePopoverSize(animated: false)
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func updatePopoverSize(animated: Bool) {
        let size = currentPopoverSize
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                popover.contentSize = size
            }
        } else {
            popover.contentSize = size
        }
    }

    @objc private func handleSizeToggleNotification() {
        isWideMode.toggle()
    }

    @objc private func toggleWideModeFromMenu() {
        isWideMode.toggle()
    }

    @objc private func toggleStartAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Could not update Start at Login"
            alert.informativeText = "\(error.localizedDescription)\n\nTip: Make sure SonosBar.app is moved to /Applications."
            alert.alertStyle = .warning
            alert.runModal()
        }
    }

    @objc private func reloadSonos() {
        NotificationCenter.default.post(name: .reloadSonos, object: nil)
    }

    @objc private func checkForUpdates() {
        Updater.shared.checkForUpdates(userInitiated: true)
    }

    @objc private func openGitHub() {
        if let url = URL(string: "https://github.com/CJ-1981/sonos-web-macOS") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

struct SonosPopoverView: View {
    @AppStorage("isWideMode") private var isWideMode = true

    var body: some View {
        VStack(spacing: 0) {
            // Minimal toolbar for layout toggle, reload, and quit
            HStack {
                Text("Sonos")
                    .font(.headline)
                Spacer()
                Button {
                    NotificationCenter.default.post(name: .toggleSonosSize, object: nil)
                } label: {
                    Image(systemName: isWideMode ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(.borderless)
                .help(isWideMode ? "Switch to Compact View" : "Switch to Wide View")

                Button {
                    NotificationCenter.default.post(name: .reloadSonos, object: nil)
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Reload")

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(.borderless)
                .help("Quit")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)

            Divider()

            // Embedded Sonos Web App
            SonosWebView(url: URL(string: "https://play.sonos.com")!)
        }
    }
}

extension Notification.Name {
    static let reloadSonos = Notification.Name("reloadSonos")
    static let toggleSonosSize = Notification.Name("toggleSonosSize")
}

struct SonosWebView: NSViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Uses the default persistent store so cookies/logins generally survive restarts
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.load(URLRequest(url: url))

        // Listen for the toolbar reload button
        context.coordinator.observeReload(for: webView)

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Nothing needed here; prevents unintended reloads on SwiftUI state changes
    }

    final class Coordinator {
        private var reloadObserver: NSObjectProtocol?

        func observeReload(for webView: WKWebView) {
            reloadObserver = NotificationCenter.default.addObserver(
                forName: .reloadSonos,
                object: nil,
                queue: .main
            ) { [weak webView] _ in
                webView?.reload()
            }
        }

        deinit {
            if let reloadObserver {
                NotificationCenter.default.removeObserver(reloadObserver)
            }
        }
    }
}
