# Development

## Requirements

| Tool | Version | Notes |
|---|---|---|
| macOS | 14+ | The app uses macOS 14 APIs. |
| Xcode | 16+ | **Required**: DynamicNotchKit uses SwiftUI's `@Entry` macro, and its plugin ships with Xcode, not Command Line Tools. |
| Swift | 6.0 | Included with Xcode 16. The package compiles under `swiftLanguageMode(.v6)`. |
| `yt-dlp` | Latest | Optional, only for YouTube Audio. |
| `ffmpeg` | Latest | Optional, only for YouTube Audio. |

Check your toolchain:

```bash
xcode-select -p
xcodebuild -version
swift --version
```

If `xcode-select` points to Command Line Tools:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

## First Project Setup

```bash
git clone https://github.com/theroich/notchtambule.git
cd notchtambule
brew install yt-dlp ffmpeg   # optional
swift build
```

To run the packaged app:

```bash
./Scripts/build-app.sh
open build/Notchtambule.app
```

`build-app.sh`:

1. selects Xcode if available,
2. builds `NotchTubeAudio` in the specified configuration (`debug` or `release`),
3. creates `build/Notchtambule.app` with `LSUIElement`, icon, and resources,
4. syncs `CFBundleExecutable` and the version,
5. ad-hoc signs the bundle for local execution.

You can also open `Package.swift` in Xcode, select the `NotchTubeAudio` scheme, and press Run.

## Tests

```bash
swift test
```

The suite uses **Swift Testing** (`import Testing`, `@Test`, `#expect`, `#require`) and does not touch the network or the real clipboard. Tests that require the main actor are marked `@MainActor`.

Best practices:

- Inject isolated `UserDefaults(suiteName:)` instances and clean up with `removePersistentDomain` in a `defer` block.
- Use `MockPasteboard` for the clipboard and `MockAutoPasteEnvironment` for Accessibility/focus.
- For modules, use `FeatureActionContext` and assert against its inspection properties (`writtenPayloads`, `lastNotification`, etc.).
- Do not rely on test execution order.

To run a subset:

```bash
swift test --filter FeatureRegistryTests
swift test --filter WordCountFeaturePluginTests
```

## Debugging

### Logs

The app uses `os.Logger` with subsystem `com.notchtube.audio`. To stream logs live:

```bash
log stream --predicate 'subsystem == "com.notchtube.audio"' --level debug
```

Available categories: `app`, `clipboard`, `metadata`, `downloads`, `notch`, `settings`, `features`.

Never log clipboard contents or user paths in public logs.

### Clipboard State

From the menu bar menu, you can force detection of the current clipboard content. In code, `ClipboardMonitor.captureCurrentPasteboard(force:)` reads the pasteboard without waiting for the timer.

### Notch

If the panel does not react to hover:

1. Check that the app has **Accessibility** permission.
2. Use the menu bar icon to open the panel manually.
3. Inspect logs under the `notch` category to verify whether the proximity monitor started.

### Global Shortcut (`⌃⌘V`) and Permissions

- **Opening the notch with `⌃⌘V`:** does not require Accessibility permission (it uses Carbon `RegisterEventHotKey`). If it does not respond, check **Settings → Clipboard & General** to see if it appears as *Shortcut unavailable* due to a conflict with another app.
- **Keyboard navigation and pasting (`↑`/`↓`, `Enter`, `Esc`):** `Enter` reuses the `AutoPasteService` flow. Without **Accessibility** permission—or when `SecureEventInput` is active in a password field—it safely falls back to **copy only** and displays the corresponding notice in the notch.
- Shortcut customization is out of scope for this release (the `HotKey` model is prepared for a future phase).

`NotchController` combines global/local monitors with a 250 ms timer; if the panel opens and closes on its own, inspect screen geometry and retention margins.

## Localization

The catalog is at `Sources/NotchTubeAudio/Resources/Localizable.xcstrings`:

- source language: `es`,
- supported languages: `es` and `en`,
- `extractionState: "manual"` for manually maintained keys.

Recommended workflow:

1. Add the new key to the JSON with both `es` and `en`.
2. Use `L10n.string("key")` or `L10n.format("key", ...)` in code.
3. Run `LocalizationTests`.
4. Verify the UI in both languages via **Settings → Language**.

Do not use `NSLocalizedString` directly in new code: the project resolves strings through `L10n` to support live language switching and deterministic tests.

### Pseudolocalization

`L10n.isPseudolocalizationEnabled` expands strings with accented characters and `⟪…⟫` delimiters while preserving format specifiers. It helps catch truncation in the notch and is intended for tests and debugging, not production.

## Code Conventions

- **Strict Swift 6.** Any type touching UI, global state, `NSPasteboard`, or `AppKit` must be `@MainActor`. Stateless services can be `Sendable`.
- **`@Observable`** for state consumed by SwiftUI (`AppState`, `SettingsManager`, `FeatureRegistry`, `ClipboardHistoryStore`, `DownloadManager`, stateful modules).
- **`@ObservationIgnored`** for dependencies that should not trigger UI updates.
- **No new singletons.** Wiring belongs in `AppEnvironment`; tests inject doubles.
- **No business logic in views.** Views call `AppState`, the registry, or a service.
- **Comments in Spanish or English, consistent** with the file you are editing.
- **Public module APIs:** document the contract with `///` when adding methods used by other modules or tests.

## Versioning and Releases

The version lives in `Info.plist` (`CFBundleShortVersionString`). The `.github/workflows/release.yml` workflow automates the rest.

### Publishing a release (recommended)

1. GitHub → **Actions** → **Release** → **Run workflow**.
2. Choose `bump`:
   - `patch`: 1.0.0 → 1.0.1
   - `minor`: 1.0.0 → 1.1.0
   - `major`: 1.0.0 → 2.0.0
   - `none`: keeps the base version
3. Optionally enter an explicit `version` (`1.4.2`), which takes precedence over `bump`.
4. The workflow:
   - computes the version from the latest `v*` tag and `Info.plist`,
   - updates `Info.plist` and commits `chore(release): vX.Y.Z` to `main`,
   - creates and pushes the `vX.Y.Z` tag,
   - builds on macOS with `Scripts/build-app.sh release`, passing `APP_VERSION` and `BUILD_NUMBER`,
   - runs `swift test` as a pre-release gate,
   - publishes the GitHub Release with notes, `.dmg`, `.zip`, and `SHA256SUMS.txt`.

### Publishing from an existing tag

```bash
git tag -a v1.2.0 -m "Notchtambule 1.2.0"
git push origin v1.2.0
```

The workflow triggers on tag push. In this path it does **not** update `Info.plist` or make a commit; **Run workflow** remains the recommended path.

### Dry run

**Run workflow** with `dry_run` enabled: builds, runs tests, and uploads artifacts to the **Actions** tab without creating a commit, tag, or release.

### Local build with a specific version

```bash
APP_VERSION=1.4.0 BUILD_NUMBER=42 ./Scripts/build-app.sh release
```

### Artifacts

- `Notchtambule-X.Y.Z.dmg` (with an `/Applications` symlink),
- `Notchtambule-X.Y.Z.zip`,
- `SHA256SUMS.txt`.

### Signing

Builds are **ad-hoc** signed. They are not notarized, so macOS may block first launch. Release notes instruct users to run:

```bash
xattr -dr com.apple.quarantine "/Applications/Notchtambule.app"
```

or **right-click → Open**.

## Troubleshooting

### `plugin for module 'SwiftUIMacros' not found`

You are using Command Line Tools instead of Xcode:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

### `yt-dlp` or `ffmpeg` not found

Open **Settings → Modules → YouTube Audio**, check the paths, or click **Auto-detect**. If you do not need audio/video downloads, disable the module.

```bash
brew install yt-dlp ffmpeg
```

### HTTP 403 when downloading from YouTube

YouTube blocks older `yt-dlp` clients. The module retries once with `youtube:player_client=web_embedded`. If it still fails:

```bash
brew upgrade yt-dlp ffmpeg
```

### Notch does not react to hover

Grant **Accessibility** permission or open the panel from the menu bar icon. On recent macOS versions, global mouse monitors may require it.

### Auto-paste only copies

Check in **Settings → Clipboard & General**:

- that "Paste when clicking a history item" is enabled,
- that Accessibility permission is granted,
- that the target field does not enable `SecureEventInput` (such as a password field).

The app safely falls back to copy-only and displays the reason.

### App does not appear in the Dock

This is intentional: `LSUIElement = true` and `NSApp.setActivationPolicy(.accessory)`. Control it from the menu bar and the notch.

### Tests fail due to preferences

Make sure the test injects an isolated `UserDefaults`. Tests must never modify `UserDefaults.standard`.

### Release is not published

Check:

1. That the tag follows the `vX.Y.Z` format.
2. That the workflow has `contents: write` permissions (already configured in the YAML).
3. That `swift test` passes on the runner.
4. The `version` job logs if the computed version is not what you expected.
