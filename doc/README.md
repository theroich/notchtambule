# Notchtambule Technical Documentation

This folder describes how the application is built and how to extend it without breaking its internal contracts. The documentation is intended for anyone maintaining the project or adding a new module.

## Entry Point

- **Product:** `NotchTubeAudio` (Swift Package executable).
- **Display name:** `Notchtambule`.
- **Bundle ID:** `com.notchtube.audio`.
- **Platform:** macOS 14+.
- **Language:** Swift 6 with `swiftLanguageMode(.v6)`.
- **UI:** SwiftUI + AppKit, using `DynamicNotchKit` for the notch window.
- **Persistence:** `UserDefaults` for preferences and `history.json` + on-disk images for history.
- **Networking:** used only by the YouTube Audio module to resolve metadata via oEmbed. Everything else runs locally.

## Index

| Document | Purpose |
|---|---|
| [`structure.md`](structure.md) | Folder tree, layers, and where to edit each part. |
| [`architecture.md`](architecture.md) | Composition root, clipboard flow, notch state, persistence, and concurrency. |
| [`creating-extensions.md`](creating-extensions.md) | Complete guide to creating a module: quick actions, prompt, activity panel, settings, localization, and tests. |
| [`plugin-api.md`](plugin-api.md) | Reference for `ClipboardFeaturePlugin`, `FeatureActionContext`, `FeatureRegistry`, and models. |
| [`development.md`](development.md) | Building, tests, localization, versioning, releases, and troubleshooting. |

## Three Ideas That Explain the Design

1. **A single orchestrator.** `AppState` receives every captured item, records it in history, and decides which module should respond. Neither views nor modules decide on their own when to open the notch.
2. **Modules are black boxes.** A module implements `ClipboardFeaturePlugin`, receives a `ClipboardItem`, and returns actions or views. It has no knowledge of `NotchController`, `NSPasteboard`, or other modules.
3. **The context is the only exit.** To write to the clipboard, request a prompt, switch tabs, hide the notch, or show a notification, a module uses `FeatureActionContext`. This keeps the flow testable and prevents hidden side effects.

## Quick Conventions

- **Module ID:** `com.notchclip.plugin.<slug>` (for example, `com.notchclip.plugin.word-count`).
- **Module folder:** `Sources/NotchTubeAudio/Features/<Name>/`.
- **Main class:** `<Name>FeaturePlugin`, `@MainActor final class`.
- **Registration:** in `Sources/NotchTubeAudio/App/AppEnvironment.swift`.
- **User-facing text:** always via `L10n`, with new keys in `Sources/NotchTubeAudio/Resources/Localizable.xcstrings` (`es` and `en`).
- **Tests:** Swift Testing (`import Testing`), marked `@MainActor` when touching UI or global state.

## Project Mental Map

```
AppEnvironment (composition root)
├── SettingsManager          persistent preferences
├── ClipboardMonitor         NSPasteboard polling
├── ClipboardHistoryStore    history, filters, deduplication, persistence
├── FeatureRegistry          module catalog and router
├── AppState                 orchestrator and notch state machine
├── NotchController          DynamicNotch window and mouse geometry
├── AutoPasteService         focus, Accessibility, and ⌘V
└── modules                  YouTube Audio, URL Cleaner, JSON Formatter, Color Converter, ...
```

## Project Status

Among other areas, the test suite covers:

- multimodal clipboard capture and confidential type filtering,
- history, deduplication, pinning, retention, and persistence,
- module registration, priorities, enabling/disabling, and trigger modes,
- `AppState` orchestration and notch presentation,
- built-in plugins, YouTube URL parser, and download queue,
- localization and settings.

See [`development.md`](development.md) to run them.
