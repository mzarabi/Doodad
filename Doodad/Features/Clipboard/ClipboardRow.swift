import SwiftUI

struct ClipboardRow: View {
    let item: ClipboardItem
    let store: ClipboardStore
    let selected: Bool

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 36, height: 36)
                .background(.primary.opacity(0.08), in: .rect(cornerRadius: 9))
            Text(item.title)
                .lineLimit(1)
            if item.isPinned {
                Spacer(minLength: 0)
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .contentShape(.rect)
        .opacity(item.isMissing ? 0.5 : 1)
        .background(selected ? AnyShapeStyle(.primary.opacity(0.12)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 13))
    }

    @ViewBuilder
    private var icon: some View {
        if let thumbnail = item.thumbnail, let image = store.data(for: thumbnail).flatMap(NSImage.init(data:)) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 36, height: 36)
                .clipShape(.rect(cornerRadius: 9))
        } else if item.kind == .color, let color = PickedColor(code: item.searchText) {
            Circle()
                .fill(color.swiftUI)
                .overlay(Circle().strokeBorder(.primary.opacity(0.2)))
                .frame(width: 22, height: 22)
        } else if let path = item.filePaths.first, !item.isMissing {
            FileThumbnail(path: path, size: CGSize(width: 24, height: 24))
        } else {
            Image(systemName: item.symbol)
                .font(.system(size: 17))
                .foregroundStyle(.primary.opacity(0.85))
        }
    }
}
