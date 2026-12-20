import CryptoKit
import Foundation
import os

/// Saves the history to encrypted files only the user can read: the list in one file, and each
/// item's data in `blobs/`.
nonisolated struct ClipboardStore: Sendable {
    let url: URL
    /// `nil` when the key isn't available. Nothing is read or written then.
    let cipher: ClipboardCipher?

    /// The real history. Tests get an empty one of their own, and leave the Keychain alone.
    static func standard() -> ClipboardStore {
        if ProcessInfo.processInfo.isTesting {
            let folder = FileManager.default.temporaryDirectory.appending(path: "DoodadTestHost-\(UUID().uuidString)")
            return ClipboardStore(
                url: folder.appending(path: "clipboard.json"), cipher: ClipboardCipher(key: SymmetricKey(size: .bits256)))
        }
        return ClipboardStore(
            url: URL.applicationSupportDirectory.appending(path: "Doodad/clipboard.json"),
            cipher: ClipboardCipher.fromKeychain())
    }

    private var folder: URL { url.deletingLastPathComponent() }
    var blobFolder: URL { folder.appending(path: "blobs") }

    func blobURL(_ name: String) -> URL { blobFolder.appending(path: name) }

    func data(for blob: String) -> Data? {
        guard let cipher, let sealed = try? Data(contentsOf: blobURL(blob)) else { return nil }
        return try? cipher.open(sealed)
    }

    /// `nil` if there is a history that can't be read, so that its data isn't thrown away.
    /// A history from before encryption is encrypted on the way.
    func load() -> [ClipboardItem]? {
        guard let cipher else { return nil }
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let opened = try? cipher.open(data) { return Self.decode(opened) }
        guard let plain = Self.decode(data) else { return nil }
        do {
            return try encrypt(plain)
        } catch {
            Logger(subsystem: "dev.zarabi.Doodad", category: "Clipboard")
                .error("Couldn't encrypt the old history: \(error.localizedDescription)")
            return nil
        }
    }

    private static func decode(_ data: Data) -> [ClipboardItem]? {
        (try? JSONDecoder().decode([SavedItem].self, from: data))?.compactMap(\.item)
    }

    /// Writes encrypted copies under new names, then the list that refers to them, which removes
    /// the originals. If it's interrupted, the original history is still whole.
    private func encrypt(_ items: [ClipboardItem]) throws -> [ClipboardItem] {
        func move(_ name: String) throws -> String? {
            guard let data = try? Data(contentsOf: blobURL(name)), let cipher else { return nil }
            let new = cipher.name(for: data)
            try write(blobs: [new: data])
            return new
        }
        let encrypted = try items.map { item in
            var item = item
            item.parts = try item.parts.map { part in
                try part.compactMap { representation in
                    var representation = representation
                    guard let name = try move(representation.blob) else { return nil }
                    representation.blob = name
                    return representation
                }
            }
            item.thumbnail = try item.thumbnail.flatMap(move)
            return item
        }
        try save(encrypted)
        return encrypted
    }

    func write(blobs: [String: Data]) throws {
        let cipher = try requireCipher()
        try makeFolders()
        for (name, data) in blobs {
            let file = blobURL(name)
            // Named after the contents, so an existing file already holds them.
            if FileManager.default.fileExists(atPath: file.path) { continue }
            try cipher.seal(data).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        }
    }

    /// Saves the list and deletes data no item refers to any more.
    func save(_ items: [ClipboardItem]) throws {
        let cipher = try requireCipher()
        try makeFolders()
        try cipher.seal(JSONEncoder().encode(items)).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        removeBlobs(notIn: Set(items.flatMap(\.blobs)))
    }

    func removeBlobs(notIn used: Set<String>) {
        let files = FileManager.default
        for name in (try? files.contentsOfDirectory(atPath: blobFolder.path)) ?? [] where !used.contains(name) {
            try? files.removeItem(at: blobURL(name))
        }
    }

    /// Deletes the whole history, readable or not.
    func removeAll() {
        try? FileManager.default.removeItem(at: url)
        removeBlobs(notIn: [])
    }

    private func requireCipher() throws -> ClipboardCipher {
        guard let cipher else { throw CocoaError(.fileWriteNoPermission) }
        return cipher
    }

    /// The folders are locked down first, so their files are never readable by others.
    private func makeFolders() throws {
        for folder in [folder, blobFolder] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        }
    }
}

/// Files were briefly kept in history. Those entries are dropped, without losing the rest.
nonisolated private struct SavedItem: Decodable {
    let item: ClipboardItem?

    private enum CodingKeys: CodingKey { case kind }

    init(from decoder: Decoder) throws {
        let kind = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(String.self, forKey: .kind)
        item = kind == "files" ? nil : try ClipboardItem(from: decoder)
    }
}
