import SwiftUI

/// The history list on the left, the selected item large on the right, on clear glass.
struct ClipboardPanelView: View {
    static let size = NSSize(width: 750, height: 500)
    private static let cornerRadius: CGFloat = 22

    let clipboard: ClipboardController
    @Bindable var state: ClipboardPanelState
    let onPick: (ClipboardItem, _ plain: Bool, _ paste: Bool) -> Void
    /// Acts on the selected item, like the keyboard shortcuts.
    let onCommand: (ClipboardCommand) -> Void
    @FocusState private var searching: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let results = clipboard.items.matching(state.query, filter: state.filter)
        let selected = results.indices.contains(state.selection) ? results[state.selection] : nil
        VStack(spacing: 0) {
            header
            Divider()
            if clipboard.isBlocked {
                Label(
                    "New copies aren't recorded. Allow Doodad in System Settings › Privacy & Security › Paste from Other Apps.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.callout)
                .padding(10)
                Divider()
            }
            if let selected {
                HStack(spacing: 0) {
                    list(results)
                        .frame(width: 270)
                    Divider()
                    VStack(spacing: 0) {
                        ClipboardDetail(item: selected, store: clipboard.store)
                        Divider()
                        actions(for: selected)
                    }
                }
            } else {
                Text(clipboard.items.isEmpty ? "Nothing copied yet" : "No matches")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            ClearGlass(cornerRadius: Self.cornerRadius, dim: 0.4, dark: scheme == .dark)
        }
        .clipShape(.rect(cornerRadius: Self.cornerRadius))
        .onAppear { searching = true }
    }

    private var header: some View {
        HStack(spacing: 12) {
            TextField("Type to filter entries…", text: $state.query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($searching)
            Picker("", selection: $state.filter) {
                ForEach(ClipboardFilter.allCases) { Text($0 == .all ? "All Types" : $0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
            .help("⌘P or ⇥ to switch")
        }
        .padding(.horizontal, 18)
        .frame(height: 56)
    }

    private func list(_ results: [ClipboardItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    Text("Most recent")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 4)
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                        ClipboardRow(item: item, store: clipboard.store, selected: index == state.selection)
                            .id(item.id)
                            .onTapGesture(count: 2) { onPick(item, false, true) }
                            .simultaneousGesture(TapGesture().onEnded { state.selection = index })
                    }
                }
                .padding(10)
            }
            .onChange(of: state.selection) { _, selection in
                if results.indices.contains(selection) { proxy.scrollTo(results[selection].id) }
            }
        }
    }

    private func actions(for item: ClipboardItem) -> some View {
        HStack(spacing: 10) {
            Button("Remove  ⌃X") { onCommand(.remove) }
            Spacer()
            if item.url != nil {
                Button("Open in Browser  ⌘O") { onCommand(.openLink) }
            }
            Button("Copy  ⌘C") { onCommand(.copy) }
            if item.kind == .richText {
                Button("Paste as Plain Text  ⇧↩") { onPick(item, true, true) }
            }
            Button("Paste  ↩") { onPick(item, false, true) }
        }
        .buttonStyle(.bordered)
        .padding(.horizontal, 14)
        .frame(height: 48)
    }
}
