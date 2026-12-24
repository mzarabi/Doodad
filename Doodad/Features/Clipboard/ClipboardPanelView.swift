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
    /// Runs an entry of the ⌘K menu.
    let onAction: (ClipboardAction) -> Void
    @FocusState private var searching: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let results = clipboard.items.matching(state.query, filter: state.filter)
        let selected = results.indices.contains(state.selection) ? results[state.selection] : nil
        VStack(spacing: 0) {
            header
            if clipboard.isBlocked {
                Label(
                    "New copies aren't recorded. Allow Doodad in System Settings › Privacy & Security › Paste from Other Apps.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.callout)
                .padding(10)
            }
            if let selected {
                HStack(spacing: 0) {
                    list(results)
                        .frame(width: 290)
                    Rectangle()
                        .fill(.primary.opacity(0.08))
                        .frame(width: 1)
                        .padding(.vertical, 6)
                    ClipboardDetail(item: selected, store: clipboard.store)
                }
            } else {
                Text(clipboard.items.isEmpty ? "Nothing copied yet" : "No matches")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            footer(for: selected)
        }
        .overlay { if state.showsActions, let selected { actionMenu(for: selected) } }
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            ClearGlass(cornerRadius: Self.cornerRadius, dim: 0.4, dark: scheme == .dark)
        }
        .clipShape(.rect(cornerRadius: Self.cornerRadius))
        .onAppear { searching = true }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.title3)
                .foregroundStyle(.secondary)
            TextField("Type to filter entries…", text: $state.query)
                .textFieldStyle(.plain)
                .font(.title2)
                .focused($searching)
            filterMenu
        }
        .padding(.horizontal, 22)
        .frame(height: 64)
    }

    private var filterMenu: some View {
        Menu {
            ForEach(ClipboardFilter.allCases) { filter in
                Button {
                    state.filter = filter
                } label: {
                    if state.filter == filter {
                        Label(filter.menuTitle, systemImage: "checkmark")
                    } else {
                        Text(filter.menuTitle)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "list.bullet")
                Text(state.filter.menuTitle)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(.secondary)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("⌘P or ⇥ to switch")
    }

    private func list(_ results: [ClipboardItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                        let section = ClipboardSection.title(for: item)
                        if index == 0 || section != ClipboardSection.title(for: results[index - 1]) {
                            sectionTitle(section)
                        }
                        ClipboardRow(item: item, store: clipboard.store, selected: index == state.selection)
                            .id(item.id)
                            .onTapGesture(count: 2) { onPick(item, false, true) }
                            .simultaneousGesture(TapGesture().onEnded { state.selection = index })
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .onChange(of: state.selection) { _, selection in
                if results.indices.contains(selection) { proxy.scrollTo(results[selection].id) }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 4)
    }

    private var pasteTitle: String {
        if let app = state.targetApp { return "Paste to \(app)" }
        return AXIsProcessTrusted() ? "Paste" : "Copy"
    }

    private func footer(for item: ClipboardItem?) -> some View {
        HStack {
            Label("Clipboard History", systemImage: "doc.on.clipboard")
                .foregroundStyle(.secondary)
                .pill()
            Spacer()
            if let item {
                HStack(spacing: 16) {
                    Button { onPick(item, false, true) } label: {
                        HStack(spacing: 8) {
                            Text(pasteTitle)
                            Keycap("↩")
                        }
                    }
                    Button { onCommand(.showActions) } label: {
                        HStack(spacing: 6) {
                            Text("Actions")
                                .foregroundStyle(.secondary)
                            Keycap("⌘")
                            Keycap("K")
                        }
                    }
                }
                .buttonStyle(.plain)
                .pill()
            }
        }
        .font(.callout)
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .padding(.top, 6)
    }

    /// Clicking outside the card closes it.
    private func actionMenu(for item: ClipboardItem) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Color.black.opacity(0.001)
                .onTapGesture { state.showsActions = false }
            VStack(spacing: 2) {
                ForEach(Array(ClipboardAction.available(for: item).enumerated()), id: \.element) { index, action in
                    HStack(spacing: 10) {
                        Image(systemName: action.symbol(for: item))
                            .frame(width: 18)
                            .foregroundStyle(.secondary)
                        Text(action.title(for: item))
                        Spacer(minLength: 16)
                        Text(action.shortcut)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .contentShape(.rect)
                    .background(index == state.actionSelection ? AnyShapeStyle(.primary.opacity(0.12)) : AnyShapeStyle(.clear),
                                in: .rect(cornerRadius: 7))
                    .onTapGesture { onAction(action) }
                }
            }
            .padding(6)
            .frame(width: 250)
            .background(.regularMaterial, in: .rect(cornerRadius: 12))
            .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
            .padding(.trailing, 14)
            .padding(.bottom, 62)
        }
    }
}

private extension View {
    /// The rounded capsule behind the footer's controls.
    func pill() -> some View {
        padding(.horizontal, 16)
            .frame(height: 38)
            .background(.primary.opacity(0.07), in: .capsule)
            .overlay(Capsule().strokeBorder(.primary.opacity(0.1)))
    }
}

private extension ClipboardFilter {
    var menuTitle: String { self == .all ? "All Types" : title }
}
