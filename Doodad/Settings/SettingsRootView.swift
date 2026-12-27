import SwiftUI

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, hyperKey, colorPicker, clipboard, keepAwake, mouse, cleaning, liveActivity, about, tweaks

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .hyperKey: "Hyper Key"
        case .colorPicker: "Color Picker"
        case .clipboard: "Clipboard"
        case .keepAwake: "Keep Awake"
        case .mouse: "Mouse"
        case .cleaning: "Cleaning"
        case .tweaks: "Tweaks"
        case .liveActivity: "Privacy Indicator"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .hyperKey: "keyboard.fill"
        case .colorPicker: "eyedropper"
        case .clipboard: "doc.on.clipboard.fill"
        case .keepAwake: "cup.and.saucer.fill"
        case .mouse: "computermouse.fill"
        case .cleaning: "sparkles"
        case .tweaks: "slider.horizontal.3"
        case .liveActivity: "eye.slash.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .hyperKey: .blue
        case .colorPicker: .pink
        case .clipboard: .orange
        case .keepAwake: .brown
        case .mouse: .cyan
        case .cleaning: .mint
        case .tweaks: .indigo
        case .liveActivity: .purple
        case .about: .teal
        }
    }

    var keywords: String {
        switch self {
        case .general, .hyperKey, .colorPicker, .clipboard, .keepAwake, .mouse, .cleaning: ""
        case .tweaks: "keyboard shortcut cut finder trash delete quit"
        case .liveActivity: "privacy keyboard mouse live activity menu bar badge"
        case .about: "version github license"
        }
    }

    var sectionTitle: String {
        switch self {
        case .general, .hyperKey, .colorPicker, .clipboard, .keepAwake, .mouse, .tweaks, .cleaning, .liveActivity: "Settings"
        case .about: "Doodad"
        }
    }

    /// The indicator only exists on macOS 27.3 and later, so older versions never see its page.
    static var groups: [[SettingsTab]] {
        var first: [SettingsTab] = [.general, .hyperKey, .colorPicker, .clipboard, .keepAwake, .mouse, .tweaks, .cleaning]
        if LiveActivityController.isSupported { first.append(.liveActivity) }
        return [first, [.about]]
    }
}

@Observable
final class SettingsNavigation {
    var selection: SettingsTab = .general
}

struct SettingsRootView: View {
    let model: AppModel
    let navigation: SettingsNavigation
    @State private var query = ""

    private var text: String { query.trimmingCharacters(in: .whitespaces) }

    private var matches: [[SettingsTab]] {
        guard !text.isEmpty else { return SettingsTab.groups }
        return SettingsTab.groups
            .map { $0.filter { $0.matches(text) } }
            .filter { !$0.isEmpty }
    }

    private func pageQuery(for tab: SettingsTab) -> String {
        tab.titleMatches(text) ? "" : text
    }

    var body: some View {
        @Bindable var navigation = navigation
        NavigationSplitView {
            List(selection: $navigation.selection) {
                ForEach(matches, id: \.first) { group in
                    Section(group.first?.sectionTitle ?? "") {
                        ForEach(group) { SidebarRow(tab: $0).tag($0) }
                    }
                }
            }
            .listStyle(.sidebar)
            .labelStyle(.titleAndIcon)
            .searchable(text: $query, placement: .sidebar, prompt: "Search")
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
        } detail: {
            page(for: navigation.selection)
                .environment(\.settingsQuery, pageQuery(for: navigation.selection))
        }
        .navigationTitle(navigation.selection.title)
        .onChange(of: query) { _, _ in
            if let first = matches.first?.first, !matches.joined().contains(navigation.selection) {
                navigation.selection = first
            }
        }
    }

    @ViewBuilder
    private func page(for tab: SettingsTab) -> some View {
        switch tab {
        case .general: GeneralSettingsView(preferences: model.preferences, access: model.access)
        case .hyperKey: HyperKeySettingsView(preferences: model.preferences, access: model.access)
        case .colorPicker: ColorPickerSettingsView(preferences: model.preferences, picker: model.colorPicker)
        case .clipboard: ClipboardSettingsView(preferences: model.preferences, clipboard: model.clipboard)
        case .keepAwake: KeepAwakeSettingsView(preferences: model.preferences, keepAwake: model.keepAwake)
        case .mouse: MouseSettingsView(preferences: model.preferences, access: model.access)
        case .tweaks: TweaksSettingsView(preferences: model.preferences, access: model.access)
        case .cleaning: CleaningSettingsView(preferences: model.preferences, cleaning: model.cleaning, access: model.access)
        case .liveActivity: IndicatorSettingsView(liveActivity: model.liveActivity)
        case .about: AboutSettingsView()
        }
    }
}

private struct SidebarRow: View {
    let tab: SettingsTab

    var body: some View {
        Label {
            Text(tab.title)
        } icon: {
            Image(systemName: tab.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(tab.tint.gradient, in: .rect(cornerRadius: 5.5))
        }
    }
}
