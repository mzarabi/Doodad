import AppKit
import Carbon.HIToolbox
import Observation
import os

/// Watches the clipboard and copies from the history.
@Observable
final class ClipboardController {
    private(set) var items: [ClipboardItem]
    /// macOS is set to ask or refuse, so copies can't be recorded without a prompt each time.
    private(set) var isBlocked = false
    /// The saved history couldn't be decrypted, so nothing is recorded until it's cleared.
    private(set) var isLocked = false

    @ObservationIgnored var disabledApps: Set<String> = []
    /// Apps that have been in front since the last check. macOS doesn't say who made a copy, and
    /// the user may have switched away before it's noticed.
    @ObservationIgnored private var recentApps: Set<String> = []
    @ObservationIgnored private var lastFrontApp: String?
    @ObservationIgnored private var activation: NSObjectProtocol?
    @ObservationIgnored let store: ClipboardStore
    @ObservationIgnored private let library: ClipboardLibrary
    @ObservationIgnored private let pasteboard = NSPasteboard.general
    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored private var changeCount = 0
    @ObservationIgnored private lazy var panel = ClipboardPanelController(clipboard: self)
    private static let log = Logger(subsystem: "dev.zarabi.Doodad", category: "Clipboard")

    init(store: ClipboardStore = .standard()) {
        self.store = store
        let saved = store.load()
        items = saved ?? []
        isLocked = saved == nil
        Self.log.notice("History: \(saved.map { "\($0.count) items" } ?? "locked", privacy: .public)")
        library = ClipboardLibrary(store: store, items: saved)
    }

    /// Old items are deleted now and as they age, whether or not new copies are being recorded.
    func setRetention(_ retention: ClipboardRetention) {
        expiry?.cancel()
        expiry = Task { [weak self, library] in
            var latest = await library.setRetention(retention)
            while !Task.isCancelled {
                self?.items = latest
                try? await Task.sleep(for: .seconds(600))
                latest = await library.expire()
            }
        }
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != (poll != nil) else { return }
        poll?.cancel()
        poll = nil
        guard enabled else { return }
        // What was copied before history was turned on is left alone.
        changeCount = pasteboard.changeCount
        watchFrontmostApp()
        Self.log.info("Clipboard access behavior: \(self.pasteboard.accessBehavior.rawValue)")
        poll = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                await self?.check()
            }
        }
    }

    private func watchFrontmostApp() {
        guard activation == nil else { return }
        activation = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let id = app?.bundleIdentifier else { return }
            MainActor.assumeIsolated { _ = self?.recentApps.insert(id) }
        }
    }

    private func check() async {
        // `.default` means macOS has never prompted for this app. Once it has, it reports `.ask`
        // until the user chooses in System Settings.
        let behavior = pasteboard.accessBehavior
        let blocked = behavior == .ask || behavior == .alwaysDeny
        if blocked != isBlocked { isBlocked = blocked }
        // Whoever was in front at the last check is the likeliest to have made a copy since.
        let previousApp = recentApps.count == 1 ? recentApps.first : lastFrontApp
        lastFrontApp = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        var sources = recentApps
        if let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier {
            sources.insert(front)
            recentApps = [front]
        }
        guard pasteboard.changeCount != changeCount else { return }
        changeCount = pasteboard.changeCount
        // Checked first, so a blocked app doesn't touch the contents and raise a prompt.
        guard !blocked else { return }
        // Some apps name themselves on the pasteboard.
        let named = pasteboard.string(forType: .init("org.nspasteboard.source"))
        if let named { sources.insert(named) }
        guard ClipboardHistory.shouldRecord(sources: sources, disabled: disabledApps),
              let copy = ClipboardCopy(reading: pasteboard) else { return }
        items = await library.record(copy, from: named ?? previousApp ?? lastFrontApp)
    }

    func clear() {
        Task {
            items = await library.clear()
            // Without the key there's still nothing that can be saved.
            isLocked = store.cipher == nil
        }
    }

    func togglePin(_ item: ClipboardItem) async {
        items = await library.togglePin(item.id)
    }

    func remove(_ item: ClipboardItem) {
        Task { items = await library.remove(item.id) }
    }

    func open(_ item: ClipboardItem) {
        guard let url = item.url else { return }
        panel.hide()
        NSWorkspace.shared.open(url)
    }

    func showPanel() {
        guard poll != nil else { return }
        Task { items = await library.expire() }
        panel.show()
    }

    func togglePanel() {
        if panel.isVisible { panel.hide() } else { showPanel() }
    }

    /// Puts the item back on the clipboard, and with `paste` sends ⌘V to the app in front. Without
    /// permission to send keys, pasting falls back to copying.
    func copy(_ item: ClipboardItem, plain: Bool = false, paste: Bool = false) {
        panel.hide()
        guard item.write(to: pasteboard, store: store, plain: plain) else { return }
        // Our own write isn't a new copy, but the item moves to the top.
        changeCount = pasteboard.changeCount
        Task { items = await library.moveToTop(item) }
        if paste { pasteIntoFrontApp() }
    }

    /// Like `copy`, with the text rewritten. The result joins the history and the original stays.
    func paste(_ item: ClipboardItem, as transform: ClipboardTransform, send: Bool = true) {
        panel.hide()
        guard let text = transform.apply(to: item.searchText) else { return }
        pasteboard.clearContents()
        guard pasteboard.setString(text, forType: .string) else { return }
        changeCount = pasteboard.changeCount
        let copy = ClipboardCopy(parts: [[NSPasteboard.PasteboardType.string.rawValue: Data(text.utf8)]])
        Task { items = await library.record(copy, from: item.app) }
        if send { pasteIntoFrontApp() }
    }

    private func pasteIntoFrontApp() {
        guard AXIsProcessTrusted() else { return }
        // Lets the panel close and focus return to the app behind it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { Self.sendPaste() }
    }

    private static func sendPaste() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: down)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }
}
