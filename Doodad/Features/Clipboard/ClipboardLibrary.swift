import Foundation
import os

/// Owns the history and its files. Being an actor keeps hashing, thumbnails and disk writes off
/// the main thread (the hyper key's event tap runs there), and one change at a time, so clean-up
/// can't delete data that's about to be referenced.
actor ClipboardLibrary {
    private static let log = Logger(subsystem: "dev.zarabi.Doodad", category: "Clipboard")

    private let store: ClipboardStore
    private var history: ClipboardHistory
    /// The saved history can't be read. It's left as it is until the user clears it.
    private var isLocked: Bool
    /// Nothing expires until the setting is known.
    private var retention = ClipboardRetention.forever

    init(store: ClipboardStore, items: [ClipboardItem]?) {
        self.store = store
        history = ClipboardHistory(items: items ?? [])
        isLocked = items == nil
        // Left behind if the app stopped between writing data and saving the list.
        if let items { store.removeBlobs(notIn: Set(items.flatMap(\.blobs))) }
    }

    /// Each change returns the list as it is afterwards.
    func record(_ copy: ClipboardCopy, from app: String? = nil) -> [ClipboardItem] {
        guard !isLocked, let cipher = store.cipher,
              var (item, blobs) = copy.makeItem(naming: cipher.name(for:)) else { return history.items }
        do {
            try store.write(blobs: blobs)
        } catch {
            Self.log.error("Couldn't save a copy: \(error.localizedDescription)")
            return history.items
        }
        item.app = app
        history.add(item)
        history.expire(retention)
        return save()
    }

    func setRetention(_ retention: ClipboardRetention) -> [ClipboardItem] {
        self.retention = retention
        // Saving also records a date for items that had none. An empty list isn't written
        // unless something expired: it may stand for a file that couldn't be read.
        return history.expire(retention) || !history.items.isEmpty ? save() : history.items
    }

    func expire() -> [ClipboardItem] {
        history.expire(retention) ? save() : history.items
    }

    func moveToTop(_ item: ClipboardItem) -> [ClipboardItem] {
        guard history.items.contains(where: { $0.id == item.id }) else { return history.items }
        history.add(item)
        return save()
    }

    func togglePin(_ id: ClipboardItem.ID) -> [ClipboardItem] {
        history.togglePin(id)
        return save()
    }

    func remove(_ id: ClipboardItem.ID) -> [ClipboardItem] {
        history.remove(id)
        return save()
    }

    func clear() -> [ClipboardItem] {
        history.clear()
        if isLocked {
            store.removeAll()
            isLocked = false
        }
        return save()
    }

    private func save() -> [ClipboardItem] {
        do {
            try store.save(history.items)
        } catch {
            Self.log.error("Couldn't save the clipboard history: \(error.localizedDescription)")
        }
        return history.items
    }
}
