import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Takes keyboard focus for searching without activating Doodad, so the app in front stays in
/// front and receives the paste.
private final class ClipboardPanel: NSPanel {
    var keyHandler: (NSEvent) -> Bool = { _ in false }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, keyHandler(event) { return }
        super.sendEvent(event)
    }
}

@Observable
private final class ClipboardPanelState {
    var query = "" { didSet { selection = 0 } }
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

    private var results: [ClipboardItem] { clipboard.history.matching(state.query) }

    func show() {
        state.query = ""
        state.selection = 0
        let panel = ClipboardPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered, defer: false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.keyHandler = { [weak self] event in self?.handle(event) ?? false }
        panel.contentView = NSHostingView(rootView: ClipboardPanelView(
            clipboard: clipboard, state: state, onPick: { [weak self] in self?.clipboard.paste($0) }))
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

    private func handle(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Escape:
            hide()
        case kVK_DownArrow:
            state.selection = min(state.selection + 1, max(results.count - 1, 0))
        case kVK_UpArrow:
            state.selection = max(state.selection - 1, 0)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if results.indices.contains(state.selection) { clipboard.paste(results[state.selection]) }
        default:
            return false
        }
        return true
    }
}

private struct ClipboardPanelView: View {
    let clipboard: ClipboardController
    @Bindable var state: ClipboardPanelState
    let onPick: (ClipboardItem) -> Void
    @FocusState private var searching: Bool

    var body: some View {
        let results = clipboard.history.matching(state.query)
        VStack(spacing: 0) {
            TextField("Search clipboard history", text: $state.query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($searching)
                .padding(14)
            Divider()
            if clipboard.isBlocked {
                Label(
                    "New copies aren't recorded. Allow Doodad in System Settings › Privacy & Security › Paste from Other Apps.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.callout)
                .padding(10)
            }
            if results.isEmpty {
                Text(state.query.isEmpty ? "Nothing copied yet" : "No matches")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                                row(item, selected: index == state.selection)
                                    .id(item.id)
                                    .onTapGesture { onPick(item) }
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: state.selection) { _, selection in
                        if results.indices.contains(selection) { proxy.scrollTo(results[selection].id) }
                    }
                }
            }
        }
        .onAppear { searching = true }
    }

    private func row(_ item: ClipboardItem, selected: Bool) -> some View {
        Text(item.text.prefix(300).trimmingCharacters(in: .whitespacesAndNewlines))
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(.rect)
            .background(selected ? AnyShapeStyle(.tint.opacity(0.25)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
    }
}
