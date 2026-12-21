# Changelog

All notable changes to SonosBar will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [1.2.3] - 2026-12-21

### Added
- Immediate floating progress panel with spinner while checking for updates, downloading, and installing.
- Menu item updates to disabled `Checking for Updates…` while a check is in progress.

## [1.2.2] - 2026-12-21

### Added
- Disabled header item showing `SonosBar vX.Y.Z` at the top of the right-click menu.

### Fixed
- Eliminated the empty SwiftUI `Settings` window that popped up when activating the app for update alerts by switching to a pure AppKit `NSApplication` entry point.

## [1.2.1] - 2026-12-21

### Added
- **Open on GitHub** item in the right-click context menu.

## [1.2.0] - 2026-12-21

### Added
- Custom macOS app icon (`Resources/AppIcon.icns`) bundled into `SonosBar.app` via `build.sh` and `Info.plist`.

## [1.1.1] - 2026-12-21

### Added
- Screenshot (`docs/screenshots/compact-view.jpg`) in [README.md](README.md).

## [1.1.0] - 2026-12-21

### Added
- **Check for Updates & Auto-Install** via GitHub Releases (`Sources/SonosBar/Updater.swift`):
  - Quietly checks `CJ-1981/sonos-web-macOS` latest release on launch (prompts only if a newer version is available).
  - Manual **Check for Updates…** item in the right-click menu.
  - One-click **Install & Restart** downloads the `.zip` asset, extracts via `ditto`, replaces `SonosBar.app`, and relaunches.
- GitHub Actions release workflow (`.github/workflows/release.yml`) to build and attach `SonosBar-vX.Y.Z.zip` automatically on pushed `v*` tags.

## [1.0.0] - 2026-12-21

### Added
- Native macOS menu bar app (`LSUIElement`) wrapping `https://play.sonos.com` in a persistent `WKWebView`.
- Swift Package Manager setup (`Package.swift`), bundle metadata (`Info.plist`), and ad-hoc signing build script (`build.sh`).
- Toolbar controls for Compact (`480 × 640`) / Wide (`960 × 700`) view toggle (persisted via `UserDefaults`), Reload, and Quit.
- `NSStatusItem` + `NSPopover` + `NSMenu` architecture with right-click context menu:
  - **Start at Login** toggle backed by `SMAppService.mainApp`.
  - **Wide View** toggle synced with the toolbar button.
  - **Reload** (`⌘R`) and **Quit SonosBar** (`⌘Q`).
