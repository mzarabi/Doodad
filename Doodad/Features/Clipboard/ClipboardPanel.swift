import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The panel's ⌘ and ⌃ shortcuts.
nonisolated enum ClipboardCommand: Equatable {
    case openLink, remove, nextFilter, copy, togglePin, showActions

    /// `character` is what the key types without modifiers, so it follows the keyboard layout.
    init?(character: String?, modifiers: NSEvent.ModifierFlags) {
        switch (character?.lowercased(), modifiers.intersection([.command, .control, .option, .shift])) {
        case ("o", .command): self = .openLink
        case ("x", .control): self = .remove
        case ("p", .command): self = .nextFilter
        case ("d", .command): self = .togglePin
        case ("k", .command): self = .showActions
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
    var selection = 0 {
        didSet {
            showsActions = false
            actionSelection = 0
        }
    }
    /// The ⌘K menu of everything that can be done with the selected item.
    /// The app in front of the panel, which a paste goes to. `nil` if it can't be told or pasting isn't allowed.
    var targetApp: String?
    var showsActions = false { didSet { if !showsActions { showsTransforms = false } } }
    /// The menu is showing the rewrites instead of the actions.
    var showsTransforms = false
    var actionSelection = 0

    func menu(for item: ClipboardItem) -> [ClipboardAction] {
        showsTransforms ? ClipboardAction.transforms(for: item) : ClipboardAction.available(for: item)
    }

    func openTransforms() {
        showsTransforms = true
        actionSelection = 0
    }

    /// Returns to the actions, on the row the rewrites were opened from.
    func closeTransforms(for item: ClipboardItem) {
        showsTransforms = false
        actionSelection = ClipboardAction.available(for: item).firstIndex(of: .showTransforms) ?? 0
    }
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
        let front = NSWorkspace.shared.frontmostApplication
        state.targetApp = AXIsProcessTrusted() && front?.processIdentifier != ProcessInfo.processInfo.processIdentifier
            ? front?.localizedName : nil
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
            onCommand: { [weak self] in self?.perform($0) },
            onAction: { [weak self] in self?.run($0) }))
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
        case .togglePin:
            if let selected { togglePin(selected) }
        case .showActions:
            state.actionSelection = 0
            state.showsActions = selected != nil && !state.showsActions
        }
    }

    private func run(_ action: ClipboardAction) {
        if action == .showTransforms { return state.openTransforms() }
        state.showsActions = false
        guard let selected else { return }
        switch action {
        case .paste: clipboard.copy(selected, paste: true)
        case .pastePlain: clipboard.copy(selected, plain: true, paste: true)
        case .copy: perform(.copy)
        case .openLink: perform(.openLink)
        case .togglePin: perform(.togglePin)
        case .remove: perform(.remove)
        case .transform(let transform): clipboard.paste(selected, as: transform)
        case .showTransforms: break
        }
    }

    /// Keys while the ⌘K menu is open. Everything else is ignored, so typing can't change the
    /// list under it.
    private func handleMenu(_ event: NSEvent, for item: ClipboardItem) {
        let actions = state.menu(for: item)
        func move(_ step: Int) {
            state.actionSelection = ClipboardAction.moved(state.actionSelection, by: step, count: actions.count)
        }
        if event.modifierFlags.intersection([.command, .control, .option, .shift]) == .control {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "j": move(1)
            case "k": move(-1)
            default: break
            }
            return
        }
        switch Int(event.keyCode) {
        case kVK_Escape:
            if state.showsTransforms { state.closeTransforms(for: item) } else { state.showsActions = false }
        case kVK_LeftArrow:
            if state.showsTransforms { state.closeTransforms(for: item) }
        case kVK_RightArrow:
            if actions.indices.contains(state.actionSelection), actions[state.actionSelection] == .showTransforms {
                state.openTransforms()
            }
        case kVK_DownArrow: move(1)
        case kVK_UpArrow: move(-1)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if event.modifierFlags.contains(.command) {
                copyHighlighted(actions, of: item)
            } else if actions.indices.contains(state.actionSelection) {
                run(actions[state.actionSelection])
            }
        default: break
        }
    }

    /// ⌘↩ in the menu copies without pasting: the rewritten text if a rewrite is highlighted.
    private func copyHighlighted(_ actions: [ClipboardAction], of item: ClipboardItem) {
        guard actions.indices.contains(state.actionSelection),
              case .transform(let transform) = actions[state.actionSelection] else { return run(.copy) }
        state.showsActions = false
        clipboard.paste(item, as: transform, send: false)
    }

    /// The item moves between the pinned and other rows, so the selection follows it.
    private func togglePin(_ item: ClipboardItem) {
        Task {
            await clipboard.togglePin(item)
            if let index = results.firstIndex(where: { $0.id == item.id }) { state.selection = index }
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
            if !event.isARepeat {
                if command != .showActions { state.showsActions = false }
                perform(command)
            }
            return true
        }
        if state.showsActions, let selected {
            handleMenu(event, for: selected)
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
                let item = results[state.selection]
                // ⌘↩ copies without pasting, ⇧↩ pastes as plain text.
                if event.modifierFlags.contains(.command) {
                    clipboard.copy(item)
                } else {
                    clipboard.copy(item, plain: event.modifierFlags.contains(.shift), paste: true)
                }
            }
        case kVK_Tab:
            cycleFilter(by: event.modifierFlags.contains(.shift) ? -1 : 1)
        default:
            return false
        }
        return true
    }
}
