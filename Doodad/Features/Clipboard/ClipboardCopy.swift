import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

/// The data of one copy, as read from a pasteboard: per pasteboard item, the types worth keeping.
/// Turning it into a history item happens off the main thread.
nonisolated struct ClipboardCopy: Sendable {
    static let maxRepresentation = 20_000_000
    static let maxTextLength = 100_000

    private static let string = "public.utf8-plain-text"
    private static let rtf = "public.rtf"
    private static let html = "public.html"
    private static let png = "public.png"
    private static let tiff = "public.tiff"
    private static let color = NSPasteboard.PasteboardType.color.rawValue
    private static let fileURL = "public.file-url"
    private static let url = "public.url"
    /// Only these are read: asking for another type can make the source app produce it.
    private static let keptTypes = [string, rtf, html, png, tiff, color, url]

    var parts: [[String: Data]]

    init(parts: [[String: Data]]) {
        self.parts = parts
    }

    /// `nil` if there's nothing to keep, or the copy is marked as not to be kept.
    @MainActor
    init?(reading pasteboard: NSPasteboard) {
        let items = pasteboard.pasteboardItems ?? []
        let types = items.flatMap { $0.types.map(\.rawValue) }
        guard ClipboardHistory.shouldRecord(types: types) else { return nil }
        // For files only the addresses are read: their names and icons would pass for text and images.
        let files = items.compactMap { $0.data(forType: .init(Self.fileURL)) }
        let hasImage = types.contains(Self.png) || types.contains(Self.tiff)
        // Some apps share a picture as a temporary file too. That file won't last, so keep the picture.
        if !files.isEmpty && !(hasImage && files.allSatisfy(Self.isTemporary)) {
            parts = files.map { [Self.fileURL: $0] }
            return
        }
        parts = items.compactMap { item in
            let offered = Set(item.types.map(\.rawValue))
            var data: [String: Data] = [:]
            for type in Self.keptTypes where offered.contains(type) {
                // TIFF is only needed when there's no PNG, and is much larger.
                if type == Self.tiff && data[Self.png] != nil { continue }
                if let value = item.data(forType: .init(type)), value.count <= Self.maxRepresentation {
                    data[type] = value
                }
            }
            return data.isEmpty ? nil : data
        }
        if parts.isEmpty { return nil }
    }

    /// The history item and the files it needs, keyed by file name.
    func makeItem(naming: (Data) -> String = ClipboardCopy.hash) -> (item: ClipboardItem, blobs: [String: Data])? {
        var blobs: [String: Data] = [:]
        func store(_ data: Data) -> String {
            let name = naming(data)
            blobs[name] = data
            return name
        }
        func representations(_ part: [String: Data], keeping types: [String]) -> [ClipboardRepresentation] {
            types.compactMap { type in
                part[type].map { ClipboardRepresentation(type: type, blob: store($0), size: $0.count) }
            }
        }

        let files = parts.compactMap { $0[Self.fileURL] }
        if !files.isEmpty && !(imageData() != nil && files.allSatisfy(Self.isTemporary)) {
            let paths = files.compactMap(Self.path).joined(separator: "\n")
            guard !paths.isEmpty, paths.count <= Self.maxTextLength else { return nil }
            return (ClipboardItem(kind: .files, searchText: paths), [:])
        }

        let text = parts.compactMap { $0[Self.string].map { String(decoding: $0, as: UTF8.self) } }
            .joined(separator: "\n")
        let isBlank = text.allSatisfy(\.isWhitespace)
        let link = Self.isLink(text)

        // A picture copied from a web page often brings its address as text.
        if isBlank || link, let image = imageData() {
            let size = Self.pixelSize(image)
            let name = store(image)
            let thumbnail = Self.thumbnail(image).map(store)
            var description = size.map { "Image \($0.width)×\($0.height)" } ?? "Image"
            if link { description += " " + text }
            let representation = ClipboardRepresentation(type: Self.png, blob: name, size: image.count)
            return (ClipboardItem(kind: .image, searchText: description, parts: [[representation]], thumbnail: thumbnail), blobs)
        }

        // A color well offers the color itself, often without any text.
        if isBlank, let data = parts.lazy.compactMap({ $0[Self.color] }).first, let code = Self.hexCode(data) {
            let kept = [representations([Self.color: data, Self.string: Data(code.utf8)], keeping: [Self.color, Self.string])]
            return (ClipboardItem(kind: .color, searchText: code, parts: kept), blobs)
        }

        guard !isBlank, text.count <= Self.maxTextLength else { return nil }
        let isRich = parts.contains { $0[Self.rtf] != nil || $0[Self.html] != nil }
        let kept = parts.map { representations($0, keeping: [Self.string, Self.rtf, Self.html, Self.url, Self.color]) }
        let kind: ClipboardKind = PickedColor(code: text) != nil ? .color : link ? .link : isRich ? .richText : .text
        return (ClipboardItem(kind: kind, searchText: text, parts: kept), blobs)
    }

    /// Finder often refers to a file by ID (`file:///.file/id=…`), which `filePathURL` resolves.
    private static func path(_ address: Data) -> String? {
        NSURL(dataRepresentation: address, relativeTo: nil).filePathURL?.path
    }

    private static func isTemporary(_ address: Data) -> Bool {
        guard let path = path(address) else { return false }
        return ["/tmp/", "/private/tmp/", "/var/folders/", "/private/var/folders/"].contains { path.hasPrefix($0) }
    }

    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func isLink(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.contains(where: \.isWhitespace), let url = URL(string: text) else { return false }
        return (url.scheme == "http" || url.scheme == "https") && url.host() != nil
    }

    private static func hexCode(_ data: Data) -> String? {
        guard let color = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data),
              let srgb = color.usingColorSpace(.sRGB) else { return nil }
        let picked = PickedColor(red: srgb.redComponent, green: srgb.greenComponent, blue: srgb.blueComponent)
        return ColorFormat.hex.string(for: picked)
    }

    /// The image as PNG.
    private func imageData() -> Data? {
        if let png = parts.lazy.compactMap({ $0[Self.png] }).first { return png }
        guard let tiff = parts.lazy.compactMap({ $0[Self.tiff] }).first,
              let source = CGImageSourceCreateWithData(tiff as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let png = Self.pngData(image), png.count <= Self.maxRepresentation else { return nil }
        return png
    }

    private static func pngData(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    private static func pixelSize(_ data: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return (width, height)
    }

    private static func thumbnail(_ data: Data) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 160,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return pngData(image)
    }
}

extension ClipboardItem {
    /// Puts the item back on a pasteboard with every type it was copied with. `plain` leaves out
    /// styling. Returns `false`, leaving the pasteboard alone, if its data is gone.
    @MainActor
    @discardableResult
    func write(to pasteboard: NSPasteboard, store: ClipboardStore, plain: Bool = false) -> Bool {
        if kind == .files && !plain {
            let urls = filePaths.filter { FileManager.default.fileExists(atPath: $0) }.map { URL(filePath: $0) as NSURL }
            guard !urls.isEmpty else { return false }
            pasteboard.clearContents()
            return pasteboard.writeObjects(urls)
        }
        if parts.isEmpty || (plain && kind != .image) {
            pasteboard.clearContents()
            return pasteboard.setString(searchText, forType: .string)
        }
        let items = parts.compactMap { part -> NSPasteboardItem? in
            let item = NSPasteboardItem()
            var isEmpty = true
            for representation in part {
                guard let data = store.data(for: representation.blob) else { continue }
                item.setData(data, forType: .init(representation.type))
                isEmpty = false
            }
            return isEmpty ? nil : item
        }
        guard !items.isEmpty else { return false }
        pasteboard.clearContents()
        return pasteboard.writeObjects(items)
    }
}
