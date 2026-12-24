import Foundation

nonisolated enum ClipboardKind: String, Codable, Sendable {
    case text, richText, link, image, color, files
}

/// One stored pasteboard type. The data lives in its own file, named after its contents.
nonisolated struct ClipboardRepresentation: Codable, Equatable, Sendable {
    var type: String
    var blob: String
    var size: Int
}

nonisolated struct ClipboardItem: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    /// When it was last copied or pasted from history.
    var date = Date.now
    var firstCopied = Date.now
    var copies = 1
    /// Pinned items stay at the top and are never deleted by age or size.
    var isPinned = false
    /// Bundle ID of the app it was copied from, as far as that can be told.
    var app: String?
    var kind: ClipboardKind
    /// The text, the color's code, a description of the image or the paths of files. What search looks through.
    var searchText: String
    /// One entry per pasteboard item, each with its types.
    /// Empty for items saved before types were kept; those paste as plain text.
    var parts: [[ClipboardRepresentation]] = []
    var thumbnail: String?

    var representations: [ClipboardRepresentation] { parts.flatMap(\.self) }
    var size: Int { representations.reduce(0) { $0 + $1.size } }
    var blobs: [String] { representations.map(\.blob) + [thumbnail].compactMap(\.self) }

    /// Files are remembered by where they are. Their contents are never stored.
    var filePaths: [String] { kind == .files ? searchText.components(separatedBy: "\n") : [] }

    /// Two items with the same key are the same copy. Text is compared by what it says, so the
    /// same words with different styling don't pile up.
    var key: String {
        switch kind {
        case .text, .richText, .link, .color: "text:" + searchText
        case .files: "files:" + searchText
        case .image: "image:" + representations.map(\.blob).joined()
        }
    }

    init(kind: ClipboardKind = .text, searchText: String, parts: [[ClipboardRepresentation]] = [], thumbnail: String? = nil) {
        self.kind = kind
        self.searchText = searchText
        self.parts = parts
        self.thumbnail = thumbnail
    }

    private enum CodingKeys: String, CodingKey {
        case id, date, firstCopied, copies, isPinned, app, kind, searchText, parts, thumbnail
        /// The only content of an item in the first, text-only format.
        case text
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        // Items saved before dates were kept count from now.
        date = try values.decodeIfPresent(Date.self, forKey: .date) ?? .now
        firstCopied = try values.decodeIfPresent(Date.self, forKey: .firstCopied) ?? date
        copies = try values.decodeIfPresent(Int.self, forKey: .copies) ?? 1
        isPinned = try values.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        app = try values.decodeIfPresent(String.self, forKey: .app)
        if let text = try values.decodeIfPresent(String.self, forKey: .text) {
            kind = .text
            searchText = text
        } else {
            kind = try values.decode(ClipboardKind.self, forKey: .kind)
            searchText = try values.decode(String.self, forKey: .searchText)
            parts = try values.decode([[ClipboardRepresentation]].self, forKey: .parts)
            thumbnail = try values.decodeIfPresent(String.self, forKey: .thumbnail)
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(date, forKey: .date)
        try values.encode(firstCopied, forKey: .firstCopied)
        try values.encode(copies, forKey: .copies)
        if isPinned { try values.encode(true, forKey: .isPinned) }
        try values.encodeIfPresent(app, forKey: .app)
        try values.encode(kind, forKey: .kind)
        try values.encode(searchText, forKey: .searchText)
        try values.encode(parts, forKey: .parts)
        try values.encodeIfPresent(thumbnail, forKey: .thumbnail)
    }
}
