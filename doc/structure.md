# Project Structure

## Folder Tree

```
notchtambule/
├── Package.swift                     # Swift Package (macOS 14+, Swift 6)
├── Package.resolved                  # Pinned version of DynamicNotchKit
├── Info.plist                        # Bundle, LSUIElement, versions, permissions
├── README.md                         # Feature overview and download instructions
├── Resources/
│   └── AppIcon.icns|svg              # App icon
├── Scripts/
│   └── build-app.sh                  # Builds and creates build/Notchtambule.app
├── .github/workflows/release.yml     # CI for tests, builds, and publishing
├── Sources/NotchTubeAudio/
│   ├── App/
│   │   ├── NotchTubeAudioApp.swift   # @main, MenuBarExtra + Settings
│   │   ├── AppDelegate.swift         # AppKit lifecycle
│   │   └── AppEnvironment.swift      # Composition root
│   ├── State/
│   │   └── AppState.swift            # Orchestrator and state machine
│   ├── Features/
│   │   ├── ClipboardFeaturePlugin.swift
│   │   ├── FeatureModels.swift
│   │   ├── FeatureRegistry.swift
│   │   ├── YouTubeAudio/
│   │   │   ├── YouTubeAudioFeaturePlugin.swift
│   │   │   ├── Models/
│   │   │   ├── Services/
│   │   │   └── Views/
│   │   ├── URLCleaner/
│   │   ├── JSONFormatter/
│   │   ├── ColorConverter/
│   │   └── FileActions/
│   ├── Models/
│   │   ├── ClipboardItem.swift
│   │   ├── ClipboardPayload.swift
│   │   └── NotchMode.swift
│   ├── Services/
│   │   ├── AutoPasteService.swift
│   │   ├── BinaryLocator.swift
│   │   ├── ClipboardHistoryStore.swift
│   │   ├── ClipboardMonitor.swift
│   │   ├── ClipboardStorage.swift
│   │   ├── LineAccumulator.swift
│   │   ├── NotchController.swift
│   │   ├── NotchGeometry.swift
│   │   └── PasteboardReader.swift
│   ├── Settings/
│   │   └── SettingsManager.swift
│   ├── Utilities/
│   │   ├── FileActions.swift
│   │   ├── L10n.swift
│   │   └── Logging.swift
│   ├── Views/
│   │   ├── NotchRootView.swift
│   │   ├── NotchHeaderTabsView.swift
│   │   ├── MenuBarContent.swift
│   │   ├── SettingsView.swift
│   │   ├── Clipboard/
│   │   └── Settings/
│   └── Resources/
│       └── Localizable.xcstrings     # es/en localization catalog
├── Tests/NotchTubeAudioTests/        # Swift Testing
└── doc/                              # This documentation
```

The `build/`, `.build/`, `.swiftpm/`, and `dist/` folders are generated artifacts and are gitignored.

## Layers and Responsibilities

| Layer | Files | Responsibility | Should NOT |
|---|---|---|---|
| **App** | `App/*` | Entry point, lifecycle, and dependency composition. | Contain business logic. |
| **State** | `State/AppState.swift` | Orchestrate capture → history → modules → notch. | Know AppKit, SwiftUI, or external process details. |
| **Features** | `Features/*` | Detect content, produce actions, and provide module views. | Touch `NSPasteboard` directly, open windows, or know about `AppState`. |
| **Models** | `Models/*` | Shared domain types. | Depend on views or concrete services. |
| **Services** | `Services/*` | Clipboard, persistence, auto-paste, notch, and processes. | Know about concrete modules. |
| **Settings** | `Settings/SettingsManager.swift` | Global preferences and per-module state in `UserDefaults`. | Present UI. |
| **Views** | `Views/*` | Notch, menu, and settings UI. | Decide business rules. |
| **Utilities** | `Utilities/*` | Localization, logging, and file actions. | Accumulate domain logic. |

## Dependency Direction

```
App
 └── State ──► Models
      ├─────► Services
      ├─────► Settings
      └─────► Features (only via the protocol and registry)

Views ──► State / Services / Settings / Models
Features ──► Models + FeatureActionContext
Services ──► Models / Settings (never Features)
```

Practical rules:

- If a view needs to perform an action, call `AppState` or an injected service; do not write to `NSPasteboard` from the view.
- If a module needs an effect, use `FeatureActionContext`; do not import `NotchController`.
- If a new service needs to notify the UI, expose observable state or a callback and wire it up in `AppEnvironment`.
- `AppEnvironment` is the only place aware of all concrete components.

## Where to Make Each Change

| I want to… | Main files |
|---|---|
| Add a module | `Features/<Name>/`, `AppEnvironment.swift` |
| Add a quick action to a module | `Features/<Name>/<Name>FeaturePlugin.swift` |
| Open a prompt on copy | `ClipboardFeaturePlugin.makePromptView`, `defaultTriggerBehavior` |
| Add an activity tab | `hasActivityPanel`, `makeActivityPanelView`, `activityPanelTitle`, `activeTasksCount` |
| Add module settings | `makeSettingsView()` and a dedicated view under `Features/<Name>/Views/` |
| Change the Settings window | `Views/SettingsView.swift`, `Views/Settings/PluginsSettingsTabView.swift` |
| Change auto-paste | `Services/AutoPasteService.swift`, `State/AppState.swift` |
| Change clipboard capture | `Services/ClipboardMonitor.swift`, `Services/PasteboardReader.swift` |
| Change history or filters | `Services/ClipboardHistoryStore.swift`, `Models/ClipboardItem.swift` |
| Change persistence | `Services/ClipboardStorage.swift` |
| Change notch geometry or timers | `Services/NotchController.swift`, `Services/NotchGeometry.swift` |
| Change copy / text strings | `Resources/Localizable.xcstrings` and `Utilities/L10n.swift` |
| Change version or packaging | `Info.plist`, `Scripts/build-app.sh`, `.github/workflows/release.yml` |

## Resources and Bundle

Swift Package processes `Sources/NotchTubeAudio/Resources` as `Bundle.module`. `L10n` looks for `Localizable.xcstrings` in that bundle first and falls back to the source tree if absent (useful for tests and running via SwiftPM).

`Scripts/build-app.sh` copies:

- the `NotchTubeAudio` executable as `Contents/MacOS/Notchtambule`,
- the resource bundle `NotchTubeAudio_NotchTubeAudio.bundle`,
- `Resources/AppIcon.icns`,
- `Info.plist` with injected version and build number.

## Tests

`Tests/NotchTubeAudioTests` contains a suite per area:

| File | Covers |
|---|---|
| `AppStateOrchestrationTests` | Capture flow, prompts, and tabs. |
| `AutoPasteServiceTests` | Permissions, focus, `⌘V`, and fallback to copy-only. |
| `BuiltInPluginsTests` | Detection and actions of built-in modules. |
| `ClipboardHistoryStoreTests` | History, deduplication, pinning, retention, and search. |
| `ClipboardMonitorTests` | Polling, confidential types, and forced capture. |
| `ClipboardNotchUITests` | Notch UI and settings composition. |
| `DownloadManagerTests` | Queue, concurrency, retries, and errors. |
| `FeatureRegistryTests` | Registration, priorities, lifecycle, and trigger behavior. |
| `LocalizationTests` | Catalog, keys, and pseudolocalization. |
| `ProcessOutputParserTests` | Parsing `yt-dlp` progress and errors. |
| `SettingsManagerTests` | Preference persistence and bounds. |
| `YouTubeURLParserTests` | YouTube URL formats. |
