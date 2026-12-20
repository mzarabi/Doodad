import QuickLookThumbnailing
import SwiftUI

/// A Quick Look preview of a file (pictures, PDFs, videos and so on), or its icon if it has none.
struct FileThumbnail: View {
    let path: String
    /// The largest size it's shown at, in points.
    let size: CGSize
    @State private var preview: CGImage?

    var body: some View {
        Group {
            if let preview {
                Image(decorative: preview, scale: 2)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: size.width > 60 ? 6 : 3))
            } else {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 96, maxHeight: 96)
            }
        }
        .frame(maxWidth: size.width, maxHeight: size.height)
        .task(id: path) {
            preview = nil
            let generated = await Self.generate(path, size: size)
            if !Task.isCancelled { preview = generated }
        }
    }

    nonisolated static func generate(_ path: String, size: CGSize) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: URL(filePath: path), size: size, scale: 2, representationTypes: .thumbnail)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
    }
}
