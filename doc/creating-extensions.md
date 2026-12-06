# How to Create an Extension (Module)

In Notchtambule, an **extension** or **module** is a Swift type that implements `ClipboardFeaturePlugin` and is registered in the app at compile time. It is not a hot-loaded bundle: the module is compiled into the executable and enabled or disabled from Settings.

A module can independently provide:

- **detection** of a content type (`canHandle`),
- **quick actions** on the history row (`quickActions`),
- a contextual **prompt** in the notch (`makePromptView`),
- an **activity tab** with a counter (`hasActivityPanel`, `makeActivityPanelView`),
- its own **settings view** (`makeSettingsView`).

## 1. Choose the Name and Identifier

Conventions:

- Folder: `Sources/NotchTubeAudio/Features/WordCount/`
- Class: `WordCountFeaturePlugin`
- ID: `com.notchclip.plugin.word-count`
- Icon: a valid SF Symbol, e.g., `textformat.abc`
- Actions: unique IDs, e.g., `com.notchclip.plugin.word-count.count.<uuid>`

The ID must be stable: it is used to persist whether the module is enabled, its trigger mode, its activity tab, and history badges. **Do not change it** once published.

## 2. Implement the Minimal Module

Create `Sources/NotchTubeAudio/Features/WordCount/WordCountFeaturePlugin.swift`:

```swift
import Foundation
import SwiftUI

@MainActor
final class WordCountFeaturePlugin: ClipboardFeaturePlugin {
    static let pluginID = "com.notchclip.plugin.word-count"

    let id: String = WordCountFeaturePlugin.pluginID
    // Simplified: in production, use L10n for all user-facing strings.
    let displayName = "Word Count"
    let summary = "Counts words and characters in copied text and copies the result."
    let iconSystemName = "textformat.abc"
    let priority: FeaturePriority = .low
    let defaultTriggerBehavior: FeatureTriggerBehavior = .historyActionOnly

    func canHandle(_ item: ClipboardItem) -> Bool {
        guard case .text(let text) = item.payload else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func quickActions(
        for item: ClipboardItem,
        context: FeatureActionContext
    ) -> [FeatureQuickAction] {
        guard case .text(let text) = item.payload, canHandle(item) else { return [] }

        let words = text.split(whereSeparator: \.isWhitespace).count
        let characters = text.count
        let result = "\(words) words · \(characters) characters"

        return [
            FeatureQuickAction(
                id: "\(id).count.\(item.id.uuidString)",
                pluginID: id,
                title: "Count: \(result)",
                iconSystemName: "textformat.abc"
            ) {
                context.writeToClipboard(.text(result))
                context.notifyUser(message: result, icon: "textformat.abc")
            }
        ]
    }
}
```

What each member does:

| Member | Required | Notes |
|---|---|---|
| `id` | Yes | Unique and stable. |
| `displayName` | Yes | Shown in Settings, tabs, and badges. |
| `summary` | Yes | Short description in Settings. |
| `iconSystemName` | Yes | SF Symbol. |
| `priority` | No | Defaults to `.normal`. |
| `defaultTriggerBehavior` | No | Defaults to `.historyActionOnly`. |
| `canHandle` | Yes | Synchronous, fast, no network or I/O. |
| `quickActions` | No | Shown on the row when `canHandle` is `true`. |

For user-facing text, use `L10n` instead of string literals. See the [localization section](#8-localization).

## 3. Register the Module

Open `Sources/NotchTubeAudio/App/AppEnvironment.swift` and add the module to the `FeatureRegistry` array:

```swift
let wordCountPlugin = WordCountFeaturePlugin()

let featureRegistry = FeatureRegistry(
    settings: settings,
    plugins: [
        youtubePlugin,
        urlCleanerPlugin,
        jsonFormatterPlugin,
        colorConverterPlugin,
        wordCountPlugin          // ← new
    ]
)
```

Also add a property if you need to access it from `AppEnvironment`:

```swift
let wordCountPlugin: WordCountFeaturePlugin
```

And assign it in the final initializer block.

There is a second place that builds a registry for compatibility: the `SettingsView(settings:)` initializer. It is only used in previews/tests or if someone instantiates the view manually. If you want that path to include the module as well, add it there:

```swift
// Sources/NotchTubeAudio/Views/SettingsView.swift
FeatureRegistry(
    settings: settings,
    plugins: [
        YouTubeAudioFeaturePlugin(settings: settings),
        URLCleanerFeaturePlugin(),
        JSONFormatterFeaturePlugin(),
        ColorConverterFeaturePlugin(),
        WordCountFeaturePlugin()          // ← consistent with AppEnvironment
    ]
)
```

The production path is `AppEnvironment`; the second registration keeps preview UI behavior consistent.

### What Happens Automatically on Registration

- The module appears in **Settings → Modules** with a toggle switch.
- If enabled (the default), `start()` is called.
- When disabled, `shutdown()` is called.
- Its `quickActions` appear on matching rows.
- Its badge appears on the row using the highest-priority matching module.
- If `hasActivityPanel == true`, a tab appears in the notch.
- If `makeSettingsView()` returns a view, it is embedded in its Settings card.

## 4. Test the Module

```bash
swift build
./Scripts/build-app.sh
open build/Notchtambule.app
```

Manual check:

1. Copy some text.
2. Open the notch and verify that the row displays the badge and action button.
3. Click the action and verify the result is copied and the notification appears.
4. In Settings → Modules, disable the module and verify the badge and buttons disappear.
5. Re-enable it and verify `start()` runs again.

## 5. Add a Contextual Prompt

A prompt is used to ask for confirmation or parameters before running an action. It appears in the notch on copy if the module is set to `.automaticPrompt`, or when invoked from an action.

### 5.1 Implement `makePromptView`

```swift
func makePromptView(
    for item: ClipboardItem,
    context: FeatureActionContext,
    onComplete: @escaping () -> Void,
    onDismiss: @escaping () -> Void
) -> AnyView? {
    guard case .text(let text) = item.payload, canHandle(item) else {
        return nil
    }

    return AnyView(
        WordCountPrompt(
            text: text,
            onConfirm: {
                let words = text.split(whereSeparator: \.isWhitespace).count
                context.writeToClipboard(.text("\(words) words"))
                onComplete()
            },
            onCancel: onDismiss
        )
    )
}
```

```swift
private struct WordCountPrompt: View {
    let text: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Count words")
                .font(.system(size: 12, weight: .semibold))

            Text("The copied text will be analyzed (\(text.count) characters).")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.65))

            HStack(spacing: 8) {
                Spacer(minLength: 0)

                Button("Cancel", action: onCancel)
                    .buttonStyle(.plain)

                Button("Count", action: onConfirm)
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(.black)
            }
        }
        .padding(4)
    }
}
```

### 5.2 Enable the Prompt

To allow the module to trigger the prompt on copy:

```swift
let defaultTriggerBehavior: FeatureTriggerBehavior = .automaticPrompt
let supportsPrompt: Bool = true
```

`supportsPrompt` has a computed default (`defaultTriggerBehavior == .automaticPrompt`), but declaring it explicitly is good practice when a real implementation exists. The Settings UI checks `pluginSupportsPrompt(_:)`, which also probes `makePromptView` with an empty item as a fallback.

### 5.3 Rules for `makePromptView`

- **Do not perform heavy work** inside it: the registry may call it to probe whether the module supports a prompt. Return the view and, if you need to load data, start it from the view lifecycle or a task-managed module method.
- **Be idempotent:** it may be called multiple times for the same item.
- **Do not retain the context longer than needed**; view actions should use it and move on.
- **Call `onComplete()`** when the action succeeds and `onDismiss()` on cancel.
- If the module has an activity panel, `onComplete()` causes `AppState` to switch to that tab automatically.

### 5.4 Request the Prompt from a Quick Action

If the module should only open the prompt on demand:

```swift
FeatureQuickAction(
    id: "\(id).open-prompt.\(item.id.uuidString)",
    pluginID: id,
    title: "Open word count",
    iconSystemName: "textformat.abc"
) {
    context.presentPluginPrompt(pluginID: id, for: item)
}
```

## 6. Add an Activity Tab

Ideal for background tasks: downloads, conversions, indexing, etc.

### 6.1 Implement the Properties

```swift
var hasActivityPanel: Bool { true }
var activityPanelTitle: String { "Word Count" }

var activeTasksCount: Int {
    runningTasks.count
}

func makeActivityPanelView(context: FeatureActionContext) -> AnyView? {
    AnyView(WordCountActivityView(plugin: self))
}
```

- `hasActivityPanel`: enables the tab.
- `activityPanelTitle`: tab label.
- `activeTasksCount`: numeric badge; `0` hides it.
- `makeActivityPanelView`: panel contents.

### 6.2 Switch to the Tab

```swift
context.switchToPluginActivity(pluginID: id)
```

Used, for instance, when confirming a prompt or queuing a task. `AppState` verifies that the module is still enabled and has a panel before showing the tab.

### 6.3 Keep the Counter Updated

The badge is computed from `activeTasksCount` on every observable update. If the module is `@Observable` and `activeTasksCount` depends on observable properties, the UI updates automatically. If state lives in an injected service, make that service observable as well or expose an observable `var` on the module.

## 7. Add Custom Settings

```swift
func makeSettingsView() -> AnyView? {
    AnyView(
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Include characters", isOn: Binding(
                get: { self.includeCharacters },
                set: { self.includeCharacters = $0 }
            ))
        }
        .padding(.vertical, 4)
    )
}
```

The view is embedded inside the module's card in **Settings → Modules** and is automatically disabled when the module is turned off.

Recommendations:

- Use `@State`/`@Bindable` on the module or an injected preferences object.
- Persist preferences in `UserDefaults` using module-specific keys, e.g., `notchtube.word-count.include-characters`.
- Do not duplicate global preferences from `SettingsManager`; global settings belong there.
- Use `L10n` for all labels.

## 8. Localization

The catalog is at `Sources/NotchTubeAudio/Resources/Localizable.xcstrings` (`sourceLanguage: "es"`). Add an entry per key with `es` and `en`:

```json
"plugin.word_count.name" : {
  "extractionState" : "manual",
  "localizations" : {
    "en" : {
      "stringUnit" : { "state" : "translated", "value" : "Word Count" }
    },
    "es" : {
      "stringUnit" : { "state" : "translated", "value" : "Contador de palabras" }
    }
  }
}
```

Usage in the module:

```swift
var displayName: String { L10n.string("plugin.word_count.name") }
var summary: String { L10n.string("plugin.word_count.summary") }

let title = L10n.string("plugin.word_count.action.count")
let message = L10n.format("plugin.word_count.notify.result", Int64(words), Int64(characters))
```

Rules:

- Do not use raw user-facing string literals in the UI.
- Format strings must use compatible specifiers (`%lld`, `%@`, `%1$@`, etc.) and `L10n.format` to apply the locale.
- Whenever you add a new key, provide **both English and Spanish**. `LocalizationTests` validates the catalog.
- For debug text or logs, use `Log.*` and English literals; they bypass the localization catalog.

## 9. Tests

### 9.1 Module Unit Test

Create `Tests/NotchTubeAudioTests/WordCountFeaturePluginTests.swift`:

```swift
import Foundation
import Testing
@testable import NotchTubeAudio

@MainActor
struct WordCountFeaturePluginTests {
    private func makeItem(_ text: String) -> ClipboardItem {
        ClipboardItem(changeCount: 1, payload: .text(text))
    }

    @Test func detectsOnlyNonEmptyText() {
        let plugin = WordCountFeaturePlugin()

        #expect(plugin.canHandle(makeItem("hello world")))
        #expect(!plugin.canHandle(makeItem("   ")))
        #expect(!plugin.canHandle(
            ClipboardItem(changeCount: 1, payload: .url(URL(string: "https://example.com")!, rawText: ""))
        ))
    }

    @Test func quickActionWritesResultToContext() throws {
        let plugin = WordCountFeaturePlugin()
        let item = makeItem("one two three")
        let context = FeatureActionContext()

        let action = try #require(plugin.quickActions(for: item, context: context).first)
        action.handler()

        #expect(context.writtenPayloads == [.text("3 words · 13 characters")])
        #expect(context.lastNotification?.message == "3 words · 13 characters")
    }
}
```

`FeatureActionContext` records calls in `writtenPayloads`, `lastPresentedPrompt`, `lastSwitchedActivityPluginID`, `hideNotchCallCount`, and `lastNotification`. It is the simplest way to test a module without opening the notch.

### 9.2 Registration and Priority Test

If the module competes with others, add a test in `FeatureRegistryTests` or create your own with an isolated `SettingsManager`:

```swift
let suiteName = "notchtube.word-count.tests.\(UUID().uuidString)"
let defaults = try #require(UserDefaults(suiteName: suiteName))
defer { defaults.removePersistentDomain(forName: suiteName) }

let settings = SettingsManager(defaults: defaults)
let registry = FeatureRegistry(settings: settings, plugins: [WordCountFeaturePlugin()])
```

This avoids polluting the user's real preferences.

### 9.3 Settings View Test

If the module has settings, verify that `makeSettingsView()` is non-`nil` and that the registry includes it. For complex views, follow the pattern in `ClipboardNotchUITests`.

### 9.4 Example of File Actions (`FileActionsFeaturePlugin`)

When a module interacts with `NSWorkspace` or `FileManager` (such as [`FileActionsFeaturePlugin`](../Sources/NotchTubeAudio/Features/FileActions/FileActionsFeaturePlugin.swift) for `ClipboardPayload.files`), wrap system operations behind an injectable `@MainActor` protocol (e.g., `FileActionPerforming`) so unit tests can verify POSIX paths, deduplication, and missing-file handling without opening Finder or launching external apps.

## 10. Common Pitfalls

| Symptom | Likely cause | Solution |
|---|---|---|
| Module does not appear in Settings | Not registered in `AppEnvironment`. | Add it to the `FeatureRegistry` array. |
| Appears in Settings but never triggers | `canHandle` returns `false` for that payload. | Check the `ClipboardPayload` `switch`. |
| Prompt does not open automatically | `defaultTriggerBehavior` is `.historyActionOnly` or user changed it. | Declare `.automaticPrompt` and `supportsPrompt = true`. |
| Prompt does not appear even in automatic mode | `makePromptView` returns `nil`. | Check the `guard` and verify the view builds. |
| Badge does not update | `activeTasksCount` does not depend on observable state. | Use `@Observable` or update an observed property. |
| Buttons do not update | Module is not `@Observable` or state lives outside. | Mark the class `@Observable` if it publishes state. |
| Result is not copied | Written directly to `NSPasteboard` instead of the context. | Use `context.writeToClipboard(...)`. |
| Item duplicated in history | Written to pasteboard without notifying the monitor. | Always use `context.writeToClipboard` or `historyStore.copyToPasteboard`. |
| Tests pollute each other across runs | Using `UserDefaults.standard`. | Inject an isolated suite. |
| Concurrency warning | Module or closures are not on the main actor. | Add `@MainActor` to the class and to closures touching UI/state. |

## 11. Checklist Before Opening a PR

- [ ] Unique, stable ID with prefix `com.notchclip.plugin.`.
- [ ] Dedicated folder under `Features/`.
- [ ] `@MainActor final class` and, if it publishes state, `@Observable`.
- [ ] Fast `canHandle` with no network, no I/O, and no side effects.
- [ ] Actions with unique IDs and localized titles.
- [ ] Clipboard writes performed exclusively via `FeatureActionContext`.
- [ ] `onComplete`/`onDismiss` called in the prompt.
- [ ] If there is an activity panel, `activeTasksCount` reflects real tasks.
- [ ] Module-specific preferences persisted under dedicated keys.
- [ ] New keys added to `Localizable.xcstrings` for both `es` and `en`.
- [ ] Registered in `AppEnvironment` (and in `SettingsView`'s compatibility initializer if applicable).
- [ ] Unit tests for the module and its actions.
- [ ] `swift test` passes.
- [ ] `./Scripts/build-app.sh` builds the app and the full flow is manually verified.
