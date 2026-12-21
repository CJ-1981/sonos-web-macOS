# <img src="Resources/AppIcon-1024.png" alt="SonosBar Icon" width="40" valign="middle" /> SonosBar

A minimal native macOS menu bar app that wraps [`https://play.sonos.com`](https://play.sonos.com) inside a persistent `WKWebView` popover—built with Swift Package Manager and `codesign`, no full Xcode required.

## Screenshots

<p align="center">
  <img src="docs/screenshots/compact-view.jpg" alt="SonosBar Compact View" width="380" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/menu.png" alt="SonosBar Right-Click Menu" width="220" />
</p>

## Features

- **Menu Bar Agent (`LSUIElement`)** — lives in the macOS menu bar with no Dock icon.
- **Persistent Web Session** — uses `WKWebsiteDataStore.default()` so cookies and logins persist across restarts.
- **Compact / Wide View Toggle** — switch between:
  - **Wide View (default):** `960 × 700` (avoids the `"Screen size unsupported"` warning).
  - **Compact View:** `480 × 640`.
  - Choice is saved across restarts in `UserDefaults` (`isWideMode`).
- **Right-Click Context Menu** on the menu bar icon:
  - **Start at Login** — toggles macOS Login Items via `SMAppService.mainApp`.
  - **Wide View** — mirrors the toolbar size toggle.
  - **Reload** (`⌘R`)
  - **Check for Updates…** — checks GitHub Releases for a newer version and offers one-click **Install & Restart**.
  - **Open on GitHub** — opens the repository page in your default browser.
  - **Quit SonosBar** (`⌘Q`)

## Requirements

- macOS 13.0 (Ventura) or later
- Apple Command Line Tools (`xcode-select --install`)

## Build & Run

```bash
# Build release binary, assemble SonosBar.app, and ad-hoc sign it
./build.sh

# Launch the app
open SonosBar.app
```

## Install & Auto-Start

```bash
cp -R SonosBar.app /Applications/
open /Applications/SonosBar.app
```

Once installed in `/Applications/`, right-click the menu bar speaker icon and enable **Start at Login**.

## Logging In with Apple Passwords

Because `webcredentials:` Associated Domains require a paid Apple Developer provisioning profile and Sonos-hosted domain verification, inline Safari-style AutoFill icons are not shown in `WKWebView`.

To sign in using your saved credentials:
1. Click the email or password field in SonosBar.
2. **Right-click → AutoFill → Passwords…** and authenticate with Touch ID.

Since cookies are stored persistently, you typically only need to sign in once.

## Project Structure

- [Package.swift](Package.swift) — SwiftPM manifest targeting macOS 13+.
- [Sources/SonosBar/SonosBarApp.swift](Sources/SonosBar/SonosBarApp.swift) — `AppDelegate` (`NSStatusItem`, `NSPopover`, `NSMenu`, `SMAppService`), toolbar view, and `WKWebView` wrapper.
- [Info.plist](Info.plist) — app bundle metadata (`LSUIElement = true`, version info).
- [build.sh](build.sh) — compiles release binary, assembles `SonosBar.app`, and ad-hoc signs it.
- [CHANGELOG.md](CHANGELOG.md) — release history.

## Versioning

This project uses [Semantic Versioning](https://semver.org/) (`MAJOR.MINOR.PATCH`). When cutting a release:
1. Update `CFBundleShortVersionString` and increment `CFBundleVersion` in `Info.plist`.
2. Update `CHANGELOG.md`.
3. Rebuild with `./build.sh`.
4. Commit and tag: `git tag -a vX.Y.Z -m "Release vX.Y.Z"`.
