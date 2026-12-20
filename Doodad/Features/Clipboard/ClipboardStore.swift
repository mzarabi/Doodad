import Foundation

/// Saves the history to a file only the user can read.
nonisolated struct ClipboardStore: Sendable {
    let url: URL

    static let standard = ClipboardStore(
        url: URL.applicationSupportDirectory.appending(path: "Doodad/clipboard.json"))

    func load() -> [ClipboardItem] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([ClipboardItem].self, from: data)) ?? []
    }

    func save(_ items: [ClipboardItem]) throws {
        let folder = url.deletingLastPathComponent()
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        // The folder is locked down first, so the file is never readable by others.
        try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try JSONEncoder().encode(items).write(to: url, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
