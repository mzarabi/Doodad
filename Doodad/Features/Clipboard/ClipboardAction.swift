import Foundation

/// What can be done with an item in the panel. The ⌘K menu lists these, and each also has a
/// shortcut of its own.
nonisolated enum ClipboardAction: Hashable {
    case paste, pastePlain, copy, openLink, togglePin, remove
    /// Opens the list of rewrites, so they don't crowd the menu.
    case showTransforms
    /// Pastes a rewritten version of the text.
    case transform(ClipboardTransform)

    /// The actions that make sense for `item`, in menu order.
    static func available(for item: ClipboardItem) -> [ClipboardAction] {
        var actions: [ClipboardAction] = [.paste]
        if item.kind == .richText { actions.append(.pastePlain) }
        actions.append(.copy)
        if item.kind == .link { actions.append(.openLink) }
        if !transforms(for: item).isEmpty { actions.append(.showTransforms) }
        actions += [.togglePin, .remove]
        return actions
    }

    /// The rewrites that would change `item`'s text.
    static func transforms(for item: ClipboardItem) -> [ClipboardAction] {
        guard item.kind != .image && item.kind != .files else { return [] }
        return ClipboardTransform.allCases
            .filter { $0.apply(to: item.searchText) != nil }
            .map { .transform($0) }
    }

    func title(for item: ClipboardItem) -> String {
        switch self {
        case .paste: "Paste"
        case .pastePlain: "Paste as Plain Text"
        case .copy: "Copy"
        case .openLink: "Open in Browser"
        case .togglePin: item.isPinned ? "Unpin" : "Pin"
        case .remove: "Remove"
        case .showTransforms: "Transform"
        case .transform(let transform): transform.title
        }
    }

    func symbol(for item: ClipboardItem) -> String {
        switch self {
        case .paste: "doc.on.clipboard"
        case .pastePlain: "textformat"
        case .copy: "doc.on.doc"
        case .openLink: "safari"
        case .togglePin: item.isPinned ? "pin.slash" : "pin"
        case .remove: "trash"
        case .showTransforms: "wand.and.sparkles"
        case .transform(let transform): transform.symbol
        }
    }

    var shortcut: String {
        switch self {
        case .paste: "↩"
        case .pastePlain: "⇧↩"
        case .copy: "⌘↩"
        case .openLink: "⌘O"
        case .togglePin: "⌘D"
        case .remove: "⌃X"
        case .showTransforms: "›"
        case .transform: ""
        }
    }

    /// The highlighted row after moving `step` rows, stopping at either end.
    static func moved(_ selection: Int, by step: Int, count: Int) -> Int {
        min(max(selection + step, 0), max(count - 1, 0))
    }
}
