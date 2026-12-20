import SwiftUI

struct SettingsItem: Hashable {
    let tab: SettingsTab
    let section: String
    let title: String
    var subtitle: String?
    var keywords = ""

    func matches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [section, title, subtitle ?? "", keywords])
    }
}

enum SettingsSearch {
    /// Every word you typed has to start a word in the text, so "space" finds "Spaces" but not "monospaced".
    static func matches(_ query: String, in fields: [String]) -> Bool {
        let wanted = words(query)
        guard !wanted.isEmpty else { return true }
        let available = fields.flatMap(words)
        return wanted.allSatisfy { word in available.contains { $0.hasPrefix(word) } }
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
}

extension ContainerValues {
    @Entry var settingsItem: SettingsItem?
}

extension EnvironmentValues {
    @Entry var settingsQuery = ""
}

extension SettingsTab {
    func matches(_ query: String) -> Bool {
        titleMatches(query)
            || SettingsSearch.matches(query, in: [keywords])
            || SettingsItem.all.contains { $0.tab == self && $0.matches(query) }
    }

    func titleMatches(_ query: String) -> Bool {
        SettingsSearch.matches(query, in: [title])
    }
}

extension SettingsItem {
    static let permission = SettingsItem(
        tab: .general, section: "Permission", title: "Accessibility",
        keywords: "permission access granted grant hyper key paste")
    static let launchAtLogin = SettingsItem(
        tab: .general, section: "Startup", title: "Launch at login", keywords: "startup")
    static let appVisibility = SettingsItem(
        tab: .general, section: "Startup", title: "Show Doodad in",
        keywords: "dock menu bar hidden reopen from finder")

    static let hyperEnabled = SettingsItem(
        tab: .hyperKey, section: "Hyper key", title: "Enable hyper key",
        subtitle: "Turn one key into several modifiers held at once.", keywords: "remap")
    static let hyperSource = SettingsItem(
        tab: .hyperKey, section: "Hyper key", title: "Key",
        subtitle: "It stops doing its normal job while this is on.",
        keywords: "caps lock command option control shift fn modifier")
    static let hyperModifiers = SettingsItem(
        tab: .hyperKey, section: "Hyper key", title: "Sends",
        keywords: "modifiers command option control shift")
    static let hyperTap = SettingsItem(
        tab: .hyperKey, section: "Hyper key", title: "When tapped alone", keywords: "escape esc")

    static let colorPick = SettingsItem(
        tab: .colorPicker, section: "Picker", title: "Pick a color", keywords: "eyedropper loupe sample")
    static let colorShortcut = SettingsItem(
        tab: .colorPicker, section: "Picker", title: "Shortcut", keywords: "hotkey keyboard")
    static let colorFormat = SettingsItem(
        tab: .colorPicker, section: "Picker", title: "Copy as", keywords: "format hex rgb hsl")
    static let recentColors = SettingsItem(
        tab: .colorPicker, section: "Recent", title: "Recent colors", keywords: "history last")

    static let clipboardEnabled = SettingsItem(
        tab: .clipboard, section: "History", title: "Keep clipboard history",
        subtitle: "The last 200 pieces of text you copy. Passwords marked by your password manager are skipped.",
        keywords: "copy paste")
    static let clipboardShortcut = SettingsItem(
        tab: .clipboard, section: "History", title: "Shortcut", keywords: "hotkey keyboard open history")
    static let clipboardClear = SettingsItem(
        tab: .clipboard, section: "History", title: "Clear history",
        subtitle: "Stored on this Mac only.", keywords: "delete forget erase")

    static let all: [SettingsItem] = [
        permission, launchAtLogin, appVisibility,
        hyperEnabled, hyperSource, hyperModifiers, hyperTap,
        colorPick, colorShortcut, colorFormat, recentColors,
        clipboardEnabled, clipboardShortcut, clipboardClear,
    ]
}
