//
//  URLOpener.swift
//  NotchTubeAudio
//

import AppKit
import Foundation

/// Abstraction over `NSWorkspace.open(_:)` so link-opening actions can be tested deterministically.
@MainActor
protocol URLOpening: AnyObject {
    @discardableResult
    func open(_ url: URL) -> Bool
}

/// Production URL opener backed by `NSWorkspace`.
@MainActor
final class SystemURLOpener: URLOpening {
    private let workspace: NSWorkspace

    init(workspace: NSWorkspace = .shared) {
        self.workspace = workspace
    }

    @discardableResult
    func open(_ url: URL) -> Bool {
        workspace.open(url)
    }
}
