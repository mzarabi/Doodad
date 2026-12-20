import ImageIO
import SwiftUI

/// The selected item, shown large, with what's known about it underneath.
struct ClipboardDetail: View {
    let item: ClipboardItem
    let store: ClipboardStore
    @State private var image: CGImage?

    var body: some View {
        VStack(spacing: 0) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            information
        }
        .task(id: item.id) { await loadImage() }
    }

    @ViewBuilder
    private var preview: some View {
        switch item.kind {
        case .color:
            VStack(spacing: 12) {
                if let color = PickedColor(code: item.searchText) {
                    Circle()
                        .fill(color.swiftUI)
                        .overlay(Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 4))
                        .frame(width: 104, height: 104)
                }
                Text(item.title)
                    .font(.title3.monospaced())
                    .textSelection(.enabled)
            }
        case .image:
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 6))
                    .padding(16)
            }
        case .files:
            VStack(spacing: 12) {
                if let path = item.filePaths.first, !item.isMissing {
                    FileThumbnail(path: path, size: CGSize(width: 450, height: 200))
                } else {
                    Image(systemName: "questionmark.folder")
                        .font(.system(size: 56))
                        .foregroundStyle(.secondary)
                }
                if item.isMissing {
                    Text("Moved or deleted").foregroundStyle(.secondary)
                }
            }
            .padding(12)
        case .text, .richText, .link:
            ScrollView {
                Text(String(item.searchText.prefix(5_000)))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
            }
            // A new item starts at the top.
            .id(item.id)
        }
    }

    private var information: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Information")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.bottom, 6)
            if let app = item.app, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) {
                row("Application") {
                    HStack(spacing: 5) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .frame(width: 16, height: 16)
                        Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
                    }
                }
            }
            row("Content type") { Text(item.typeName) }
            if let path = item.filePaths.first {
                if item.filePaths.count > 1 {
                    row("Files") { Text(item.filePaths.count.formatted()) }
                }
                row(item.filePaths.count > 1 ? "Names" : "Name") {
                    Text(item.title)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.title)
                }
                row("Location") {
                    Text(((path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            if item.kind == .text || item.kind == .richText {
                row("Characters") { Text(item.searchText.count.formatted()) }
            }
            row("Times copied") { Text(item.copies.formatted()) }
            row("Last copied") { Text(Self.format(item.date)) }
            row("First copied") { Text(Self.format(item.firstCopied)) }
        }
        .font(.callout)
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }

    private func row(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            value()
        }
        .padding(.vertical, 2.5)
        .overlay(alignment: .bottom) { Divider().opacity(0.5) }
    }

    private static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        formatter.doesRelativeDateFormatting = true
        return formatter.string(from: date)
    }

    /// Decoded off the main thread and no larger than it's shown.
    private func loadImage() async {
        image = nil
        guard item.kind == .image, let blob = item.representations.first?.blob else { return }
        let store = store
        let loaded = await Task.detached { store.data(for: blob).flatMap(Self.downsampled) }.value
        if !Task.isCancelled { image = loaded }
    }

    nonisolated private static func downsampled(_ data: Data) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 1_000,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
