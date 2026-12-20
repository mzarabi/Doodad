import SwiftUI

struct ClipboardRow: View {
    let item: ClipboardItem
    let store: ClipboardStore
    let selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 20, height: 20)
            Text(item.title)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .contentShape(.rect)
        .opacity(item.isMissing ? 0.5 : 1)
        .background(selected ? AnyShapeStyle(.primary.opacity(0.12)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 9))
    }

    @ViewBuilder
    private var icon: some View {
        if let thumbnail = item.thumbnail, let image = store.data(for: thumbnail).flatMap(NSImage.init(data:)) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 3))
        } else if item.kind == .color, let color = PickedColor(code: item.searchText) {
            Circle()
                .fill(color.swiftUI)
                .overlay(Circle().strokeBorder(.primary.opacity(0.2)))
                .frame(width: 16, height: 16)
        } else if let path = item.filePaths.first, !item.isMissing {
            FileThumbnail(path: path, size: CGSize(width: 20, height: 20))
        } else {
            Image(systemName: item.symbol)
                .foregroundStyle(.secondary)
        }
    }
}
