import AppKit
import os

/// Replaces a copied link with a version that has its tracking parameters removed.
final class LinkCleanerController {
    private let pasteboard: NSPasteboard
    private var poll: Task<Void, Never>?
    private var changeCount: Int
    private static let log = Logger(subsystem: "dev.zarabi.Doodad", category: "LinkCleaner")

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
        changeCount = pasteboard.changeCount
    }

    func start() {
        guard poll == nil else { return }
        changeCount = pasteboard.changeCount
        poll = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                self?.check()
            }
        }
    }

    func stop() {
        poll?.cancel()
        poll = nil
    }

    /// Cleans what's on the pasteboard now. Returns whether it changed.
    @discardableResult
    func check() -> Bool {
        guard pasteboard.changeCount != changeCount else { return false }
        changeCount = pasteboard.changeCount
        // Checked first, so a blocked app doesn't touch the contents and raise a prompt.
        let behavior = pasteboard.accessBehavior
        guard behavior != .ask, behavior != .alwaysDeny else { return false }
        let types = pasteboard.types?.map(\.rawValue) ?? []
        guard ClipboardHistory.shouldRecord(types: types),
              let text = pasteboard.string(forType: .string),
              let cleaned = LinkCleaner.clean(text) else { return false }
        pasteboard.clearContents()
        pasteboard.setString(cleaned, forType: .string)
        // Our own write isn't a new copy.
        changeCount = pasteboard.changeCount
        Self.log.info("Removed tracking from a copied link")
        return true
    }
}
