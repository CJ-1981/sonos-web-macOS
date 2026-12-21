# Changelog

All notable changes to SonosBar will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-21

### Added
- Native macOS menu bar app (`LSUIElement`) wrapping `https://play.sonos.com` in a persistent `WKWebView`.
- Swift Package Manager setup (`Package.swift`), bundle metadata (`Info.plist`), and ad-hoc signing build script (`build.sh`).
- Toolbar controls for Compact (`480 × 640`) / Wide (`960 × 700`) view toggle (persisted via `UserDefaults`), Reload, and Quit.
- `NSStatusItem` + `NSPopover` + `NSMenu` architecture with right-click context menu:
  - **Start at Login** toggle backed by `SMAppService.mainApp`.
  - **Wide View** toggle synced with the toolbar button.
  - **Reload** (`⌘R`) and **Quit SonosBar** (`⌘Q`).
