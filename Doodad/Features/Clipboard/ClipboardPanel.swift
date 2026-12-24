import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The panel's ⌘ and ⌃ shortcuts.
nonisolated enum ClipboardCommand: Equatable {
    case openLink, remove, nextFilter, copy

    /// `character` is what the key types without modifiers, so it follows the keyboard layout.
    init?(character: String?, modifiers: NSEvent.ModifierFlags) {
        switch (character?.lowercased(), modifiers.intersection([.command, .control, .option, .shift])) {
        case ("o", .command): self = .openLink
        case ("x", .control): self = .remove
        case ("p", .command): self = .nextFilter
        case ("c", .command): self = .copy
        default: return nil
        }
    }
}

/// Takes keyboard focus for searching without activating Doodad, so the app in front stays in
/// front, ready for ⌘V.
private final class ClipboardPanel: NSPanel {
    var keyHandler: (NSEvent) -> Bool = { _ in false }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, keyHandler(event) { return }
        super.sendEvent(event)
    }
}

@Observable
final class ClipboardPanelState {
    var query = "" { didSet { selection = 0 } }
    var filter = ClipboardFilter.all { didSet { selection = 0 } }
    var selection = 0
}

final class ClipboardPanelController: NSObject, NSWindowDelegate {
    private unowned let clipboard: ClipboardController
    private let state = ClipboardPanelState()
    private var panel: ClipboardPanel?

    var isVisible: Bool { panel?.isVisible ?? false }

    init(clipboard: ClipboardController) {
        self.clipboard = clipboard
    }

    private var results: [ClipboardItem] { clipboard.items.matching(state.query, filter: state.filter) }

    func show() {
        state.query = ""
        state.filter = .all
        state.selection = 0
        let size = ClipboardPanelView.size
        let panel = ClipboardPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.keyHandler = { [weak self] event in self?.handle(event) ?? false }
        panel.contentView = NSHostingView(rootView: ClipboardPanelView(
            clipboard: clipboard, state: state,
            onPick: { [weak self] in self?.clipboard.copy($0, plain: $1, paste: $2) },
            onCommand: { [weak self] in self?.perform($0) }))
        panel.center()
        hide()
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        let closing = panel
        panel = nil
        closing?.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    private var selected: ClipboardItem? {
        results.indices.contains(state.selection) ? results[state.selection] : nil
    }

    private func perform(_ command: ClipboardCommand) {
        switch command {
        case .openLink:
            if let selected { clipboard.open(selected) }
        case .remove:
            if let selected { remove(selected) }
        case .nextFilter:
            cycleFilter(by: 1)
        case .copy:
            if let selected { clipboard.copy(selected) }
        }
    }

    private func remove(_ item: ClipboardItem) {
        // Removing the last row moves the selection up to the one that becomes last.
        state.selection = max(min(state.selection, results.count - 2), 0)
        clipboard.remove(item)
    }

    private func moveSelection(by step: Int) {
        state.selection = min(max(state.selection + step, 0), max(results.count - 1, 0))
    }

    private func cycleFilter(by step: Int) {
        let all = ClipboardFilter.allCases
        state.filter = all[((all.firstIndex(of: state.filter) ?? 0) + step + all.count) % all.count]
    }

    private func handle(_ event: NSEvent) -> Bool {
        if let command = ClipboardCommand(character: event.charactersIgnoringModifiers, modifiers: event.modifierFlags) {
            // A held key mustn't delete one entry after another.
            if !event.isARepeat { perform(command) }
            return true
        }
        // Plain j and k type into the search field, so vim-style movement takes ⌃.
        if event.modifierFlags.intersection([.command, .control, .option, .shift]) == .control {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "j":
                moveSelection(by: 1)
                return true
            case "k":
                moveSelection(by: -1)
                return true
            default:
                break
            }
        }
        switch Int(event.keyCode) {
        case kVK_Escape:
            hide()
        case kVK_DownArrow:
            moveSelection(by: 1)
        case kVK_UpArrow:
            moveSelection(by: -1)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if results.indices.contains(state.selection) {
                clipboard.copy(results[state.selection], plain: event.modifierFlags.contains(.shift), paste: true)
            }
        case kVK_Tab:
            cycleFilter(by: event.modifierFlags.contains(.shift) ? -1 : 1)
        default:
            return false
        }
        return true
    }
}
