//
//  OpenLinkActionTests.swift
//  NotchTubeAudioTests
//

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NotchTubeAudio

@MainActor
private final class MockURLOpener: URLOpening {
    var resultToReturn = true
    private(set) var openedURLs: [URL] = []

    @discardableResult
    func open(_ url: URL) -> Bool {
        openedURLs.append(url)
        return resultToReturn
    }
}

@MainActor
private final class MockLinkPresenter: NotchPresenting {
    private(set) var presentPromptCount = 0
    private(set) var presentPanelCalls: [TimeInterval?] = []
    private(set) var hideCount = 0

    func presentPrompt() {
        presentPromptCount += 1
    }

    func presentPanel(autoHideAfter seconds: TimeInterval?) {
        presentPanelCalls.append(seconds)
    }

    func hide() {
        hideCount += 1
    }
}

@MainActor
struct OpenLinkActionTests {
    private struct Harness {
        let appState: AppState
        let presenter: MockLinkPresenter
        let historyStore: ClipboardHistoryStore
        let featureRegistry: FeatureRegistry
        let urlOpener: MockURLOpener
        let settings: SettingsManager
        let defaults: UserDefaults
        let suiteName: String
        let tempDir: URL

        func cleanup() {
            defaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    private func makeHarness(plugins: [any ClipboardFeaturePlugin] = []) throws -> Harness {
        let suiteName = "notchtube.openlink.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)

        let settings = SettingsManager(defaults: defaults)
        settings.persistClipboardHistory = false

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotchTubeOpenLinkTests-\(UUID().uuidString)", isDirectory: true)
        let storage = ClipboardStorage(baseDirectory: tempDir, debounceInterval: 0)
        let historyStore = ClipboardHistoryStore(
            settings: settings,
            storage: storage,
            pasteboard: MockPasteboard()
        )
        let featureRegistry = FeatureRegistry(settings: settings, plugins: plugins)
        let urlOpener = MockURLOpener()
        let appState = AppState(
            settings: settings,
            historyStore: historyStore,
            featureRegistry: featureRegistry,
            urlOpener: urlOpener
        )
        let presenter = MockLinkPresenter()
        appState.presenter = presenter

        return Harness(
            appState: appState,
            presenter: presenter,
            historyStore: historyStore,
            featureRegistry: featureRegistry,
            urlOpener: urlOpener,
            settings: settings,
            defaults: defaults,
            suiteName: suiteName,
            tempDir: tempDir
        )
    }

    @Test func webURLValidationAcceptsHTTPAndHTTPSAndRejectsNonWebOrNonURLPayloads() throws {
        let httpsURL = try #require(URL(string: "https://example.com/path?q=1"))
        let httpURL = try #require(URL(string: "http://localhost:8080/status"))
        let fileURL = URL(fileURLWithPath: "/tmp/test.txt")
        let mailtoURL = try #require(URL(string: "mailto:user@example.com"))
        let jsURL = try #require(URL(string: "javascript:alert(1)"))
        let hostlessHTTP = try #require(URL(string: "https:///path"))

        let httpsItem = ClipboardItem(changeCount: 1, payload: .url(httpsURL, rawText: httpsURL.absoluteString))
        let httpItem = ClipboardItem(changeCount: 2, payload: .url(httpURL, rawText: httpURL.absoluteString))
        let fileSchemeItem = ClipboardItem(changeCount: 3, payload: .url(fileURL, rawText: fileURL.absoluteString))
        let mailtoItem = ClipboardItem(changeCount: 4, payload: .url(mailtoURL, rawText: mailtoURL.absoluteString))
        let jsItem = ClipboardItem(changeCount: 5, payload: .url(jsURL, rawText: jsURL.absoluteString))
        let hostlessItem = ClipboardItem(changeCount: 6, payload: .url(hostlessHTTP, rawText: hostlessHTTP.absoluteString))
        let textItem = ClipboardItem(changeCount: 7, payload: .text("https://example.com"))
        let filesItem = ClipboardItem(changeCount: 8, payload: .files([fileURL]))
        let imageItem = ClipboardItem(changeCount: 9, payload: .image(ImagePayload(size: CGSize(width: 10, height: 10), tiffOrPngData: Data([1, 2, 3]))))

        #expect(httpsItem.webURL == httpsURL)
        #expect(httpItem.webURL == httpURL)
        #expect(fileSchemeItem.webURL == nil)
        #expect(mailtoItem.webURL == nil)
        #expect(jsItem.webURL == nil)
        #expect(hostlessItem.webURL == nil)
        #expect(textItem.webURL == nil)
        #expect(filesItem.webURL == nil)
        #expect(imageItem.webURL == nil)
    }

    @Test func openLinkOpensBrowserAndHidesNotchOnSuccess() throws {
        let harness = try makeHarness()
        defer { harness.cleanup() }

        let url = try #require(URL(string: "https://swift.org/documentation"))
        let linkItem = ClipboardItem(changeCount: 1, payload: .url(url, rawText: url.absoluteString))
        harness.historyStore.record(linkItem)
        harness.appState.showPanelFromHover()

        let didOpen = harness.appState.openLink(for: linkItem)

        #expect(didOpen == true)
        #expect(harness.urlOpener.openedURLs == [url])
        #expect(harness.appState.activeNotification == nil)
        #expect(harness.appState.notchMode == .idle)
        #expect(harness.presenter.hideCount == 1)
    }

    @Test func openLinkShowsErrorNotificationAndKeepsNotchOpenOnFailure() throws {
        let previousLanguage = forceSpanishLanguage()
        defer { L10n.currentLanguage = previousLanguage }

        let harness = try makeHarness()
        defer { harness.cleanup() }

        harness.urlOpener.resultToReturn = false
        let url = try #require(URL(string: "https://example.com"))
        let linkItem = ClipboardItem(changeCount: 1, payload: .url(url, rawText: url.absoluteString))
        harness.historyStore.record(linkItem)
        harness.appState.showPanelFromHover()

        let didOpen = harness.appState.openLink(for: linkItem)

        #expect(didOpen == false)
        #expect(harness.urlOpener.openedURLs == [url])
        #expect(harness.appState.notchMode == .showingPanel(tab: .clipboardHistory))
        #expect(harness.presenter.hideCount == 0)
        #expect(harness.appState.activeNotification == FeatureUserNotification(
            message: L10n.string("clipboard.row.open_link.failed"),
            icon: "exclamationmark.triangle"
        ))
    }

    @Test func openLinkIgnoresNonLinkAndNonHTTPItems() throws {
        let harness = try makeHarness()
        defer { harness.cleanup() }

        let textItem = ClipboardItem(changeCount: 1, payload: .text("Nota normal"))
        let fileSchemeURL = URL(fileURLWithPath: "/tmp/example.txt")
        let nonHTTPURLItem = ClipboardItem(changeCount: 2, payload: .url(fileSchemeURL, rawText: fileSchemeURL.absoluteString))

        harness.appState.showPanelFromHover()

        #expect(harness.appState.openLink(for: textItem) == false)
        #expect(harness.appState.openLink(for: nonHTTPURLItem) == false)
        #expect(harness.urlOpener.openedURLs.isEmpty)
        #expect(harness.presenter.hideCount == 0)
        #expect(harness.appState.notchMode == .showingPanel(tab: .clipboardHistory))
    }

    @Test func openSelectedClipboardLinkWorksInKeyboardNavigationMode() throws {
        let harness = try makeHarness()
        defer { harness.cleanup() }

        // Empty selection -> safe no-op
        #expect(harness.appState.openSelectedClipboardLink() == false)

        let url = try #require(URL(string: "https://developer.apple.com/documentation"))
        let linkItem = ClipboardItem(
            capturedAt: Date().addingTimeInterval(-10),
            changeCount: 1,
            payload: .url(url, rawText: url.absoluteString)
        )
        let textItem = ClipboardItem(
            capturedAt: Date(),
            changeCount: 2,
            payload: .text("Texto más reciente")
        )
        harness.historyStore.record(linkItem)
        harness.historyStore.record(textItem)
        harness.appState.openClipboardFromHotKey()

        // Currently selected is textItem -> openSelectedClipboardLink returns false
        #expect(harness.appState.selectedClipboardItem?.id == textItem.id)
        #expect(harness.appState.openSelectedClipboardLink() == false)
        #expect(harness.urlOpener.openedURLs.isEmpty)

        // Move down to linkItem -> opens in browser and hides notch
        harness.appState.moveClipboardSelection(.down)
        #expect(harness.appState.selectedClipboardItem?.id == linkItem.id)
        #expect(harness.appState.openSelectedClipboardLink() == true)
        #expect(harness.urlOpener.openedURLs == [url])
        #expect(harness.appState.notchMode == .idle)
        #expect(harness.presenter.hideCount == 1)
    }

    @Test func rowShowsOpenLinkActionOnlyForWebLinksAndNotchRendersWithoutOverflow() async throws {
        let suiteName = "notchtube.openlink.ui.\(UUID().uuidString)"
        let isolatedDefaults = try #require(UserDefaults(suiteName: suiteName))
        isolatedDefaults.removePersistentDomain(forName: suiteName)
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let youtubePlugin = YouTubeAudioFeaturePlugin(settings: SettingsManager(defaults: isolatedDefaults))
        let urlCleanerPlugin = URLCleanerFeaturePlugin()
        let harness = try makeHarness(plugins: [youtubePlugin, urlCleanerPlugin])
        defer { harness.cleanup() }

        let trackedYTURL = try #require(URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ&utm_source=share&si=abc123"))
        let linkItem = ClipboardItem(
            changeCount: 1,
            payload: .url(trackedYTURL, rawText: trackedYTURL.absoluteString),
            sourceApp: ClipboardSourceApp(bundleIdentifier: "com.apple.Safari", localizedName: "Safari")
        )
        let textItem = ClipboardItem(changeCount: 2, payload: .text("Solo texto"))

        let linkRowWithAction = ClipboardItemRowView(
            item: linkItem,
            quickActions: harness.featureRegistry.quickActions(for: linkItem, context: harness.appState.actionContext),
            matchedPlugins: harness.featureRegistry.matchingPlugins(for: linkItem),
            isCopiedFeedbackActive: false,
            onCopy: {},
            onOpenLink: {},
            onTogglePin: {},
            onRemove: {}
        )
        let linkRowWithoutAction = ClipboardItemRowView(
            item: linkItem,
            quickActions: [],
            matchedPlugins: [],
            isCopiedFeedbackActive: false,
            onCopy: {},
            onTogglePin: {},
            onRemove: {}
        )
        let textRowWithAction = ClipboardItemRowView(
            item: textItem,
            quickActions: [],
            matchedPlugins: [],
            isCopiedFeedbackActive: false,
            onCopy: {},
            onOpenLink: {},
            onTogglePin: {},
            onRemove: {}
        )

        #expect(linkRowWithAction.showsOpenLinkAction == true)
        #expect(linkRowWithoutAction.showsOpenLinkAction == false)
        #expect(textRowWithAction.showsOpenLinkAction == false)

        harness.historyStore.record(linkItem)
        harness.appState.openClipboardFromHotKey()

        let modes: [(AppLanguage, Bool)] = [
            (.spanish, false),
            (.english, false),
            (.english, true)
        ]

        for (language, pseudo) in modes {
            await Task.yield()
            L10n.withLanguage(language, pseudolocalized: pseudo) {
                let hosting = NSHostingView(rootView: NotchRootView(appState: harness.appState))
                hosting.frame = NSRect(x: 0, y: 0, width: NotchMetrics.contentWidth, height: 360)
                hosting.layoutSubtreeIfNeeded()
                #expect(hosting.fittingSize.width <= NotchMetrics.contentWidth)
            }
        }
    }
}
