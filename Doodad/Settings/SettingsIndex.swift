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
        keywords: "permission access granted grant hyper key window management mouse scroll cleaning")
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
        subtitle: "Text, images, colors, links and files you copy.",
        keywords: "copy paste pictures screenshots formatting")
    static let clipboardRetention = SettingsItem(
        tab: .clipboard, section: "History", title: "Keep history for",
        subtitle: "Older copies are deleted. Pinned items stay.", keywords: "expire retention day week month year forever age")
    static let clipboardShortcut = SettingsItem(
        tab: .clipboard, section: "History", title: "Shortcut", keywords: "hotkey keyboard open history")
    static let disabledApps = SettingsItem(
        tab: .clipboard, section: "Privacy", title: "Disabled Applications",
        subtitle: "Clipboard changes from these applications will not be recorded.",
        keywords: "password keychain 1password bitwarden exclude ignore block apps")
    static let clipboardClear = SettingsItem(
        tab: .clipboard, section: "History", title: "Clear history",
        subtitle: "Encrypted and stored on this Mac only, up to 500 MB.", keywords: "delete forget erase storage encryption private")

    static let cleansLinks = SettingsItem(
        tab: .clipboard, section: "Links", title: "Clean copied links",
        subtitle: "Removes tracking like utm_source and fbclid from links you copy.",
        keywords: "url tracking strip utm fbclid gclid remove parameters privacy")

    static let keepAwake = SettingsItem(
        tab: .keepAwake, section: "Keep awake", title: "Keep Mac awake",
        keywords: "sleep caffeine insomnia on off")
    static let keepAwakeDuration = SettingsItem(
        tab: .keepAwake, section: "Keep awake", title: "Turn on for",
        subtitle: "Used by the switch, the shortcut and the Dock menu.", keywords: "duration timer hours minutes")
    static let keepAwakeShortcut = SettingsItem(
        tab: .keepAwake, section: "Keep awake", title: "Shortcut", keywords: "hotkey keyboard toggle")
    static let keepsScreenOn = SettingsItem(
        tab: .keepAwake, section: "Behavior", title: "Keep the screen on too",
        subtitle: "Otherwise the display may sleep while the Mac keeps working.", keywords: "display monitor")
    static let keepAwakeAtLaunch = SettingsItem(
        tab: .keepAwake, section: "Behavior", title: "Turn on when Doodad opens", keywords: "startup launch automatic")
    static let stopsOnLowBattery = SettingsItem(
        tab: .keepAwake, section: "Behavior", title: "Turn off on low battery",
        subtitle: "At 20% or less, when not plugged in.", keywords: "power charger")
    static let colorsMenuBarIcon = SettingsItem(
        tab: .keepAwake, section: "Behavior", title: "Colour the menu bar icon",
        subtitle: "Lights it up while the Mac is kept awake, and drains as a timer runs out.", keywords: "color indicator")

    static let windowsEnabled = SettingsItem(
        tab: .windows, section: "Window management", title: "Move windows with shortcuts",
        subtitle: "Halves, quarters and more for the window you're using.", keywords: "snap tile resize arrange")

    static let windowsRepeatAction = SettingsItem(
        tab: .windows, section: "Window management", title: "Press again to",
        subtitle: "What pressing a half or quarter a second time does.",
        keywords: "repeat cycle sizes thirds quarters width display")

    static let pointerDrag = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Move and resize with modifiers",
        subtitle: "Hold the keys and move the pointer over a window.", keywords: "drag mouse trackpad")
    static let pointerMove = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Move", keywords: "drag modifiers keys")
    static let pointerResize = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Resize", keywords: "drag modifiers keys size")
    static let pointerResizeMode = SettingsItem(
        tab: .windows, section: "Move and resize", title: "Resize from", keywords: "corner classic closest mode")

    static let reversesMouseScroll = SettingsItem(
        tab: .mouse, section: "Scrolling", title: "Reverse scroll wheel direction",
        subtitle: "Only for a mouse. The trackpad keeps its own direction.",
        keywords: "natural scrolling mouse wheel reverse flip invert")

    static let scrollDistanceMode = SettingsItem(
        tab: .mouse, section: "Distance", title: "Distance per notch",
        subtitle: "Move the same amount for every notch, however fast you spin.",
        keywords: "scroll speed lines pixels fixed acceleration mouse wheel")

    static let scrollLines = SettingsItem(
        tab: .mouse, section: "Distance", title: "Lines per notch", keywords: "scroll distance speed lines mouse wheel")

    static let scrollPixels = SettingsItem(
        tab: .mouse, section: "Distance", title: "Pixels per notch", keywords: "scroll distance speed pixels mouse wheel")

    static let scrollsPrecisely = SettingsItem(
        tab: .mouse, section: "Scroll modifiers", title: "Hold ⌥ to scroll precisely",
        subtitle: "The wheel moves a quarter as far.", keywords: "option alt slow fine mouse wheel")

    static let scrollsSwiftly = SettingsItem(
        tab: .mouse, section: "Scroll modifiers", title: "Hold ⌃ to scroll swiftly",
        subtitle: "The wheel moves four times as far.", keywords: "control ctrl fast quick mouse wheel")

    static let zoomsWithScroll = SettingsItem(
        tab: .mouse, section: "Scroll modifiers", title: "Hold ⌘ to zoom",
        subtitle: "Scrolling presses ⌘+ and ⌘− in the app.", keywords: "command zoom in out magnify mouse wheel")

    static let cleaningStart = SettingsItem(
        tab: .cleaning, section: "Cleaning mode", title: "Clean the keyboard",
        subtitle: "Locks the keys so you can wipe them.", keywords: "lock wipe disable")
    static let cleaningDuration = SettingsItem(
        tab: .cleaning, section: "Cleaning mode", title: "Unlock after",
        keywords: "duration timer seconds minutes countdown")
    static let cleaningShortcut = SettingsItem(
        tab: .cleaning, section: "Cleaning mode", title: "Shortcut", keywords: "hotkey keyboard")
    static let cleaningLocksPointer = SettingsItem(
        tab: .cleaning, section: "Cleaning mode", title: "Lock the trackpad and mouse too",
        subtitle: "Ignores clicks and scrolling. Only the countdown unlocks them.", keywords: "pointer cursor click")

    static let indicatorAccess = SettingsItem(
        tab: .liveActivity, section: "Access", title: "Settings file access",
        keywords: "permission allow grant file plist save")
    static let indicatorApps = SettingsItem(
        tab: .liveActivity, section: "Apps", title: "Hidden applications",
        subtitle: "These apps won't bring up the keyboard and mouse indicator.",
        keywords: "privacy indicator keyboard mouse live activity accessing menu bar badge hide")

    static func windowShortcut(_ action: WindowAction) -> SettingsItem {
        SettingsItem(
            tab: .windows, section: "Shortcuts", title: action.title,
            keywords: "window hotkey keyboard snap tile")
    }

    static let all: [SettingsItem] = [
        permission, launchAtLogin, appVisibility,
        hyperEnabled, hyperSource, hyperModifiers, hyperTap,
        colorPick, colorShortcut, colorFormat, recentColors,
        clipboardEnabled, clipboardRetention, clipboardShortcut, clipboardClear, disabledApps, cleansLinks,
        keepAwake, keepAwakeDuration, keepAwakeShortcut,
        keepsScreenOn, keepAwakeAtLaunch, stopsOnLowBattery, colorsMenuBarIcon,
        windowsEnabled, windowsRepeatAction,
        pointerDrag, pointerMove, pointerResize, pointerResizeMode,
        cleaningStart, cleaningDuration, cleaningShortcut, cleaningLocksPointer,
        reversesMouseScroll, scrollDistanceMode, scrollLines, scrollPixels, scrollsPrecisely, scrollsSwiftly, zoomsWithScroll,
        indicatorAccess, indicatorApps,
    ] + WindowAction.allCases.map { windowShortcut($0) }
}
