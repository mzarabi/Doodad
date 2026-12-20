import AppKit
import Carbon.HIToolbox
import Observation
import os

/// Watches the clipboard, keeps the history and pastes from it.
@Observable
final class ClipboardController {
    private(set) var history: ClipboardHistory
    /// macOS is set to ask or refuse, so copies can't be recorded without a prompt each time.
    private(set) var isBlocked = false

    @ObservationIgnored private let store: ClipboardStore
    @ObservationIgnored private let pasteboard = NSPasteboard.general
    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var changeCount = 0
    @ObservationIgnored private lazy var panel = ClipboardPanelController(clipboard: self)
    private static let log = Logger(subsystem: "dev.zarabi.Doodad", category: "Clipboard")

    init(store: ClipboardStore = .standard) {
        self.store = store
        history = ClipboardHistory(items: store.load())
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != (poll != nil) else { return }
        poll?.cancel()
        poll = nil
        guard enabled else { return }
        // What was copied before history was turned on is left alone.
        changeCount = pasteboard.changeCount
        Self.log.info("Clipboard access behavior: \(self.pasteboard.accessBehavior.rawValue)")
        poll = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                self?.check()
            }
        }
    }

    private func check() {
        // `.default` means macOS has never prompted for this app. Once it has, it reports `.ask`
        // until the user chooses in System Settings.
        let behavior = pasteboard.accessBehavior
        let blocked = behavior == .ask || behavior == .alwaysDeny
        if blocked != isBlocked { isBlocked = blocked }
        guard pasteboard.changeCount != changeCount else { return }
        changeCount = pasteboard.changeCount
        // Checked first, so a blocked app doesn't touch the contents and raise a prompt.
        guard !blocked else { return }
        let types = pasteboard.types?.map(\.rawValue) ?? []
        guard ClipboardHistory.shouldRecord(types: types),
              let text = pasteboard.string(forType: .string) else { return }
        history.add(text)
        save()
    }

    func clear() {
        history.clear()
        save()
    }

    func showPanel() {
        guard poll != nil else { return }
        panel.show()
    }

    func togglePanel() {
        if panel.isVisible { panel.hide() } else { showPanel() }
    }

    /// Puts the item on the clipboard and, with Accessibility, pastes it into the app in front.
    func paste(_ item: ClipboardItem) {
        panel.hide()
        pasteboard.clearContents()
        pasteboard.setString(item.text, forType: .string)
        // Our own write isn't a new copy, but the item moves to the top.
        changeCount = pasteboard.changeCount
        history.add(item.text)
        save()
        guard AXIsProcessTrusted() else { return }
        Task {
            // Gives the previous window time to take keyboard focus back.
            try? await Task.sleep(for: .milliseconds(80))
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: down)
                event?.flags = .maskCommand
                event?.post(tap: .cgSessionEventTap)
            }
        }
    }

    private func save() {
        do {
            try store.save(history.items)
        } catch {
            Self.log.error("Couldn't save the clipboard history: \(error.localizedDescription)")
        }
    }
}
