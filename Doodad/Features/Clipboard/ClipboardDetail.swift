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
                    .font(.system(size: 16))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(22)
            }
            .id(item.id)
        }
    }

    /// Label and value pairs, drawn as striped rows. Counts and dates that say nothing new are left out.
    private var information: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Information")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack {
                    Text(row.title).foregroundStyle(.secondary)
                    Spacer(minLength: 16)
                    row.value
                }
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(index.isMultiple(of: 2) ? AnyShapeStyle(.primary.opacity(0.06)) : AnyShapeStyle(.clear),
                            in: .rect(cornerRadius: 8))
            }
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
    }

    private var rows: [(title: String, value: AnyView)] {
        var rows: [(String, AnyView)] = []
        if let app = item.app, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) {
            rows.append(("Source", AnyView(
                HStack(spacing: 6) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                        .resizable()
                        .frame(width: 18, height: 18)
                    Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
                })))
        }
        rows.append(("Content type", AnyView(Text(item.typeName))))
        if let path = item.filePaths.first {
            if item.filePaths.count > 1 {
                rows.append(("Files", AnyView(Text(item.filePaths.count.formatted()))))
            }
            rows.append((item.filePaths.count > 1 ? "Names" : "Name", AnyView(
                Text(item.title).lineLimit(1).truncationMode(.middle).help(item.title))))
            rows.append(("Location", AnyView(
                Text(((path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1).truncationMode(.middle))))
        }
        if item.kind == .text || item.kind == .richText {
            rows.append(("Characters", AnyView(Text(item.searchText.count.formatted()))))
        }
        if item.copies > 1 {
            rows.append(("Times copied", AnyView(Text(item.copies.formatted()))))
        }
        rows.append(("Copied", AnyView(Text(Self.format(item.date)))))
        if item.date.timeIntervalSince(item.firstCopied) > 60 {
            rows.append(("First copied", AnyView(Text(Self.format(item.firstCopied)))))
        }
        return rows
    }

    private static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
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
