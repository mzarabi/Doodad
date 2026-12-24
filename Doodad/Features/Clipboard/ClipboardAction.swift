import Foundation

/// What can be done with an item in the panel. The ⌘K menu lists these, and each also has a
/// shortcut of its own.
nonisolated enum ClipboardAction: CaseIterable, Equatable {
    case paste, pastePlain, copy, openLink, togglePin, remove

    /// The actions that make sense for `item`, in menu order.
    static func available(for item: ClipboardItem) -> [ClipboardAction] {
        allCases.filter { action in
            switch action {
            case .pastePlain: item.kind == .richText
            case .openLink: item.kind == .link
            default: true
            }
        }
    }

    func title(for item: ClipboardItem) -> String {
        switch self {
        case .paste: "Paste"
        case .pastePlain: "Paste as Plain Text"
        case .copy: "Copy"
        case .openLink: "Open in Browser"
        case .togglePin: item.isPinned ? "Unpin" : "Pin"
        case .remove: "Remove"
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
        }
    }

    /// The highlighted row after moving `step` rows, stopping at either end.
    static func moved(_ selection: Int, by step: Int, count: Int) -> Int {
        min(max(selection + step, 0), max(count - 1, 0))
    }
}
