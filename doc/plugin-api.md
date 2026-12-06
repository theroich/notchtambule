# Plugin API Reference

All types on this page live in the `NotchTubeAudio` target and are imported via `@testable import NotchTubeAudio` in tests.

## `ClipboardFeaturePlugin`

Core protocol. It is `@MainActor`, `AnyObject`, and `Identifiable` (`id` is `String`).

```swift
@MainActor
protocol ClipboardFeaturePlugin: AnyObject, Identifiable {
    var id: String { get }
    var displayName: String { get }
    var summary: String { get }
    var iconSystemName: String { get }
    var priority: FeaturePriority { get }
    var defaultTriggerBehavior: FeatureTriggerBehavior { get }
    var supportsPrompt: Bool { get }

    func start()
    func shutdown()

    func canHandle(_ item: ClipboardItem) -> Bool

    func quickActions(
        for item: ClipboardItem,
        context: FeatureActionContext
    ) -> [FeatureQuickAction]

    func makePromptView(
        for item: ClipboardItem,
        context: FeatureActionContext,
        onComplete: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) -> AnyView?

    var hasActivityPanel: Bool { get }
    var activityPanelTitle: String { get }
    var activeTasksCount: Int { get }
    func makeActivityPanelView(context: FeatureActionContext) -> AnyView?

    func makeSettingsView() -> AnyView?
}
```

### Requirements and Defaults

| Member | Required | Default value | Contract |
|---|---|---|---|
| `id` | Yes | — | Unique, stable, prefixed with `com.notchclip.plugin.`. |
| `displayName` | Yes | — | User-facing name; may use `L10n`. |
| `summary` | Yes | — | One- or two-line description for Settings. |
| `iconSystemName` | Yes | — | Valid SF Symbol. |
| `priority` | No | `.normal` | Orders prompts and actions. |
| `defaultTriggerBehavior` | No | `.historyActionOnly` | Initial behavior if the user has not changed it. |
| `supportsPrompt` | No | `defaultTriggerBehavior == .automaticPrompt` | Declares prompt support. |
| `start()` | No | empty | Called on registration if enabled, and when re-enabled. |
| `shutdown()` | No | empty | Called when disabled, replaced, or on app quit. |
| `canHandle` | Yes | — | Synchronous, fast, no network or I/O. |
| `quickActions` | No | `[]` | Row actions; called only when `canHandle` is `true`. |
| `makePromptView` | No | `nil` | Contextual prompt view. |
| `hasActivityPanel` | No | `false` | Adds an activity tab. |
| `activityPanelTitle` | No | `displayName` | Tab title. |
| `activeTasksCount` | No | `0` | Tab badge; `0` hides it. |
| `makeActivityPanelView` | No | `nil` | Tab contents. |
| `makeSettingsView` | No | `nil` | View embedded in Settings. |

### Call Order

```
register(plugin)
  ├── if another with the same id exists → shutdown() on the previous one
  ├── if enabled → start()
  └── stores the plugin in the catalog

item capture
  ├── matchingPlugins → canHandle(item)
  ├── primaryPromptPlugin → makePromptView(...) (probe)
  ├── quickActions(for:context:)
  └── makePromptView(...) (actual presentation, if applicable)

disable
  └── shutdown()

re-enable
  └── start()
```

`makePromptView` may be invoked multiple times for the same item, even before anything is presented. It must be cheap and idempotent.

## `FeaturePriority`

```swift
enum FeaturePriority: Int, Comparable, Sendable {
    case low = 10
    case normal = 50
    case high = 100
}
```

`matchingPlugins(for:)` sorts from highest to lowest. Ties preserve registration order.

## `FeatureTriggerBehavior`

```swift
enum FeatureTriggerBehavior: String, Codable, Sendable, CaseIterable {
    case automaticPrompt
    case historyActionOnly
}
```

| Case | Effect |
|---|---|
| `.automaticPrompt` | Opens the module's prompt when copying a matching item. |
| `.historyActionOnly` | Opens nothing automatically; only shows actions in history. |

The effective value is read with `FeatureRegistry.triggerBehavior(for:)` and persisted with `setTriggerBehavior(_:for:)`.

## `FeatureQuickAction`

```swift
struct FeatureQuickAction: Identifiable {
    let id: String
    let pluginID: String
    let title: String
    let iconSystemName: String
    let handler: @MainActor () -> Void
}
```

- `id`: unique per action and per item. Standard pattern is `"\(pluginID).<action>.\(item.id.uuidString)"`.
- `pluginID`: ID of the module creating it.
- `title`: tooltip and accessibility label. Localize it.
- `iconSystemName`: icon for the circular button.
- `handler`: executed on the main actor when clicked.

Actions appear in the order returned by `matchingPlugins` (descending priority). If there are many, the row can feel crowded; be selective.

## `FeatureActionContext`

`@MainActor` object that gives a module controlled access to the system. It also records calls for tests.

```swift
@MainActor
final class FeatureActionContext {
    static var noop: FeatureActionContext { get }

    private(set) var writtenPayloads: [ClipboardPayload]
    private(set) var lastPresentedPrompt: (pluginID: String, item: ClipboardItem)?
    private(set) var lastSwitchedActivityPluginID: String?
    private(set) var hideNotchCallCount: Int
    private(set) var lastNotification: FeatureUserNotification?

    func writeToClipboard(_ payload: ClipboardPayload)
    func presentPluginPrompt(pluginID: String, for item: ClipboardItem)
    func switchToPluginActivity(pluginID: String)
    func hideNotch()
    func notifyUser(message: String, icon: String)
}
```

| Method | Real effect | Typical use |
|---|---|---|
| `writeToClipboard` | Writes to `NSPasteboard`, records the result in history, and re-annotates detected modules without duplicating or triggering prompts. | Copying the result of a transformation. |
| `presentPluginPrompt` | Opens the module's prompt for the item. | Opening a prompt from a quick action. |
| `switchToPluginActivity` | Switches to the module's activity tab. | After queuing a task. |
| `hideNotch` | Collapses the notch. | Closing after an action. |
| `notifyUser` | Shows a brief toast with an icon. | Confirmations and errors. |

`FeatureActionContext.noop` is a side-effect-free context useful for evaluating views or checking whether a module produces actions.

## `FeatureUserNotification`

```swift
struct FeatureUserNotification: Equatable, Sendable {
    let message: String
    let icon: String
}
```

Shown temporarily in the notch and exposed via `AppState.activeNotification`.

## `FeatureRegistry`

Observable catalog and router. It is `@MainActor @Observable`.

```swift
@MainActor
@Observable
final class FeatureRegistry {
    private(set) var plugins: [any ClipboardFeaturePlugin]

    init(settings: SettingsManager, plugins: [any ClipboardFeaturePlugin] = [])

    func register(_ plugin: any ClipboardFeaturePlugin)
    func unregister(id: String)
    func plugin(withID id: String) -> (any ClipboardFeaturePlugin)?

    func isPluginEnabled(_ id: String) -> Bool
    func setPluginEnabled(_ id: String, _ enabled: Bool)
    func triggerBehavior(for id: String) -> FeatureTriggerBehavior
    func setTriggerBehavior(_ behavior: FeatureTriggerBehavior, for id: String)
    func pluginSupportsPrompt(_ plugin: any ClipboardFeaturePlugin) -> Bool

    func matchingPlugins(for item: ClipboardItem) -> [any ClipboardFeaturePlugin]
    func primaryPromptPlugin(
        for item: ClipboardItem,
        context: FeatureActionContext = .noop
    ) -> (any ClipboardFeaturePlugin)?
    func quickActions(
        for item: ClipboardItem,
        context: FeatureActionContext
    ) -> [FeatureQuickAction]

    var activityPanelPlugins: [any ClipboardFeaturePlugin] { get }
    var totalActiveTasksCount: Int { get }

    func startAllEnabled()
    func shutdownAll()
}
```

Notable behavior:

- `register` replaces a module with the same `id` and calls `shutdown()` on the previous one.
- A module without a saved preference is **enabled** by default.
- `setPluginEnabled` persists to `SettingsManager` and calls `start()`/`shutdown()`.
- `primaryPromptPlugin` skips disabled modules, non-matching modules, modules set to `.historyActionOnly`, or modules whose `makePromptView` returns `nil`.
- `totalActiveTasksCount` sums `activeTasksCount` across enabled modules and is used for the menu bar icon.

## Clipboard Models

### `ClipboardItem`

```swift
struct ClipboardItem: Identifiable, Equatable, Sendable, Codable {
    let id: UUID
    let capturedAt: Date
    let changeCount: Int
    let payload: ClipboardPayload
    let sourceApp: ClipboardSourceApp?
    var isPinned: Bool
    var detectedFeatureIDs: [String]

    var contentType: ClipboardContentType { get }
    var contentHash: String { get }
    var previewTitle: String { get }
    var previewSubtitle: String? { get }
}
```

- `detectedFeatureIDs`: populated by `AppState` before saving; used for badges and persisting which modules recognized the item.
- `contentHash`: stable deduplication key.
- `previewTitle` / `previewSubtitle`: ready-to-display row text, already localized.

### `ClipboardPayload`

```swift
enum ClipboardPayload: Equatable, Sendable, Codable {
    case text(String)
    case url(URL, rawText: String)
    case files([URL])
    case image(ImagePayload)
}
```

Useful properties:

- `contentType`: `.plainText`, `.url`, `.image`, `.fileURLs`, `.colorHex`, `.codeSnippet`.
- `contentHash`: type prefix + SHA-256.
- `stringValue`: text representation for text, URL, or file paths; `nil` for images.

### `ClipboardContentType`

```swift
enum ClipboardContentType: String, Codable, Sendable, CaseIterable {
    case plainText
    case url
    case image
    case fileURLs
    case colorHex
    case codeSnippet
}
```

`colorHex` and `codeSnippet` are heuristics derived from `ClipboardPayload.contentType` for text.

### `ImagePayload`

```swift
struct ImagePayload: Equatable, Sendable, Codable {
    let width: Double
    let height: Double
    let tiffOrPngData: Data
    let sha256Hash: String

    var size: CGSize { get }
    init?(data: Data)
    static func computeSHA256(for data: Data) -> String
}
```

### `ClipboardSourceApp`

```swift
struct ClipboardSourceApp: Equatable, Sendable, Codable {
    let bundleIdentifier: String?
    let localizedName: String?
}
```

## Notch State

### `NotchMode`

```swift
enum NotchMode: Equatable, Sendable {
    case idle
    case promptingFeature(pluginID: String, item: ClipboardItem)
    case showingPanel(tab: NotchPanelTab)

    var isPrompting: Bool { get }
    var isShowingPanel: Bool { get }
}
```

### `NotchPanelTab`

```swift
enum NotchPanelTab: Equatable, Hashable, Sendable {
    case clipboardHistory
    case pluginActivity(pluginID: String)
}
```

### `NotchPresenting`

```swift
@MainActor
protocol NotchPresenting: AnyObject {
    func presentPrompt()
    func presentPanel(autoHideAfter seconds: TimeInterval?)
    func hide()
    func hideImmediatelyForAutoPaste() async
}
```

`AppState.presenter` is `weak`, so `NotchController` must be kept alive externally (`AppEnvironment` holds it).

## Auto-Paste Result

### `PasteResult`

```swift
enum PasteResult: Equatable, Sendable {
    case pasted
    case copiedOnly(reason: AutoPasteSkipReason)

    var didPaste: Bool { get }
}
```

### `AutoPasteSkipReason`

```swift
enum AutoPasteSkipReason: Equatable, Sendable {
    case disabledInSettings
    case forcedCopyModifier
    case accessibilityPermissionMissing
    case secureEventInputActive
    case noTargetApplication
    case eventSynthesisFailed

    var userFacingMessage: String? { get }
}
```

## `SettingsManager` and Modules

`SettingsManager` is `@MainActor @Observable` and persists every change to `UserDefaults`.

Methods used by the module system:

```swift
func isPluginEnabled(_ pluginID: String) -> Bool
func setPluginEnabled(_ pluginID: String, _ enabled: Bool)
func triggerBehavior(
    for pluginID: String,
    defaultBehavior: FeatureTriggerBehavior = .historyActionOnly
) -> FeatureTriggerBehavior
func setTriggerBehavior(_ behavior: FeatureTriggerBehavior, for pluginID: String)
```

Relevant global properties:

| Property | Type | Range / value |
|---|---|---|
| `appLanguage` | `AppLanguage` | `.system`, `.spanish`, `.english` |
| `downloadDirectory` | `URL` | Downloads folder |
| `defaultFormat` | `AudioFormat` | `.mp3`, `.wav` |
| `ytDlpPath` / `ffmpegPath` | `String` | Absolute paths |
| `isClipboardMonitoringEnabled` | `Bool` | — |
| `ignoreConfidentialPasteboardTypes` | `Bool` | — |
| `maxClipboardHistoryItems` | `Int` | 10…500 |
| `persistClipboardHistory` | `Bool` | — |
| `autoPasteOnSelect` | `Bool` | — |
| `promptAutoDismissSeconds` | `Double` | 3…15 |

## Localization

```swift
enum L10n {
    static var effectiveLanguageCode: String { get }
    static var currentLocale: Locale { get }

    static func string(_ key: String, languageCode: String? = nil) -> String
    static func string(_ key: String, locale: Locale) -> String
    static func format(
        _ key: String,
        languageCode: String? = nil,
        _ arguments: CVarArg...
    ) -> String
    static func formatByteCount(_ bytes: Int, locale: Locale? = nil) -> String
}
```

- `L10n.string("key")` resolves in the active language.
- `L10n.format("key", arg1, arg2)` applies the locale and format specifiers.
- If a key is missing, it falls back to Spanish, and if still missing, returns the key itself. Always provide both `es` and `en`.

## Injectable Protocols for Tests

### `PasteboardReading`

Clipboard abstraction used by `ClipboardMonitor`, `ClipboardHistoryStore`, and their tests.

```swift
@MainActor
protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    var types: [NSPasteboard.PasteboardType] { get }

    func string(forType type: NSPasteboard.PasteboardType) -> String?
    func data(forType type: NSPasteboard.PasteboardType) -> Data?
    func readFileURLs() -> [URL]
    func frontmostSourceApp() -> ClipboardSourceApp?
    @discardableResult func write(_ payload: ClipboardPayload) -> Int
}
```

`SystemPasteboardReader` is the production implementation. See `ClipboardMonitorTests` for a `MockPasteboard` example.

### `AutoPasteSystemEnvironment`

Allows simulating Accessibility, `SecureEventInput`, focus, and key synthesis in `AutoPasteServiceTests`.

### `YouTubeMetadataFetching`

Allows substituting the oEmbed service in `YouTubeAudioFeaturePlugin`.

## `Logging`

```swift
enum Log {
    static let app: Logger
    static let clipboard: Logger
    static let metadata: Logger
    static let downloads: Logger
    static let notch: Logger
    static let settings: Logger
    static let features: Logger
}
```

Use `Log.<category>.info/debug/warning/error` with `privacy: .public` only for non-sensitive data. Never log clipboard contents.
