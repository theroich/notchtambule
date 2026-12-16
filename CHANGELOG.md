# Changelog

All notable changes to **Notchtambule**. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/).

Releases prior to 0.1.6 are documented in the [release notes](https://github.com/theroich/notchtambule/releases).

## [0.1.8] - 2026-12-16

### Added

- **Clipboard links: open copied links in the default browser.** Every link-type (`http`/`https`) item in the clipboard history now shows an "Open in default browser" action button, and supports `⌘↵` when navigating with `⌃⌘V` (with a contextual footer hint).

### Changed

- **Documentation:** translated README, changelog, and technical documentation to English.

## [0.1.7] - 2026-11-24

### Changed

- **UI: the "Pinned" filter pill no longer displays the 📌 emoji.** It keeps the system pin icon and leaves clean text in both English ("Pinned") and Spanish ("Fijados").

## [0.1.6] - 2026-11-24

### Fixed

- **File Actions: the app crashed when opening a file path in the terminal** (reproduced with Ghostty; equally affected Terminal, iTerm2, Warp, kitty, and Alacritty). The `completionHandler` passed to `NSWorkspace.open(_:withApplicationAt:configuration:completionHandler:)` inherited `@MainActor` isolation from `SystemFileActionPerformer`, but AppKit invokes it on a concurrent queue (`com.apple.launchservices.open-queue`): the Swift 6 runtime executor check failed and the process terminated with `SIGTRAP` (`dispatch_assert_queue`). The closure is now marked `@Sendable`, the localized terminal name is resolved before the call—on the main actor—and only `Sendable` values are used inside the closure. ([#24](https://github.com/theroich/notchtambule/issues/24))
