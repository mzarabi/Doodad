import Foundation
import Observation

@Observable
final class Preferences {
    @ObservationIgnored private let defaults: UserDefaults

    var appVisibility: AppVisibility { didSet { defaults.set(appVisibility.rawValue, forKey: Keys.appVisibility) } }

    var hyperEnabled: Bool { didSet { defaults.set(hyperEnabled, forKey: Keys.hyperEnabled) } }
    var hyperSource: HyperKeySource { didSet { defaults.set(hyperSource.rawValue, forKey: Keys.hyperSource) } }
    var hyperModifiers: Set<HyperModifier> {
        didSet { defaults.set(hyperModifiers.map(\.rawValue).sorted(), forKey: Keys.hyperModifiers) }
    }
    var hyperTapAction: HyperTapAction { didSet { defaults.set(hyperTapAction.rawValue, forKey: Keys.hyperTapAction) } }

    var colorFormat: ColorFormat { didSet { defaults.set(colorFormat.rawValue, forKey: Keys.colorFormat) } }
    var recentColors: [PickedColor] { didSet { store(recentColors, forKey: Keys.recentColors) } }
    var colorShortcut: Shortcut { didSet { store(colorShortcut, forKey: Keys.colorShortcut) } }

    var clipboardEnabled: Bool { didSet { defaults.set(clipboardEnabled, forKey: Keys.clipboardEnabled) } }
    /// Bundle IDs of apps whose copies aren't recorded.
    var disabledApps: [String] { didSet { defaults.set(disabledApps, forKey: Keys.disabledApps) } }
    var clipboardRetention: ClipboardRetention {
        didSet { defaults.set(clipboardRetention.rawValue, forKey: Keys.clipboardRetention) }
    }
    /// Removes tracking parameters from links as they're copied.
    var cleansLinks: Bool { didSet { defaults.set(cleansLinks, forKey: Keys.cleansLinks) } }
    var clipboardShortcut: Shortcut { didSet { store(clipboardShortcut, forKey: Keys.clipboardShortcut) } }

    var keepAwakeDuration: KeepAwakeDuration {
        didSet { defaults.set(keepAwakeDuration.rawValue, forKey: Keys.keepAwakeDuration) }
    }
    var keepAwakeShortcut: Shortcut { didSet { store(keepAwakeShortcut, forKey: Keys.keepAwakeShortcut) } }
    var keepsScreenOn: Bool { didSet { defaults.set(keepsScreenOn, forKey: Keys.keepsScreenOn) } }
    var keepAwakeAtLaunch: Bool { didSet { defaults.set(keepAwakeAtLaunch, forKey: Keys.keepAwakeAtLaunch) } }
    var stopsOnLowBattery: Bool { didSet { defaults.set(stopsOnLowBattery, forKey: Keys.stopsOnLowBattery) } }
    var colorsMenuBarIcon: Bool { didSet { defaults.set(colorsMenuBarIcon, forKey: Keys.colorsMenuBarIcon) } }

    /// Turns a scroll wheel's direction around. A trackpad keeps its own direction.
    var reversesMouseScroll: Bool { didSet { defaults.set(reversesMouseScroll, forKey: Keys.reversesMouseScroll) } }
    /// Holding ⌥ makes the wheel scroll slowly, ⌃ quickly, and ⌘ zooms.
    var scrollsPrecisely: Bool { didSet { defaults.set(scrollsPrecisely, forKey: Keys.scrollsPrecisely) } }
    var scrollsSwiftly: Bool { didSet { defaults.set(scrollsSwiftly, forKey: Keys.scrollsSwiftly) } }
    var zoomsWithScroll: Bool { didSet { defaults.set(zoomsWithScroll, forKey: Keys.zoomsWithScroll) } }

    /// How far one wheel notch moves the page, instead of macOS's own speed-up.
    var scrollDistanceMode: ScrollDistanceMode { didSet { defaults.set(scrollDistanceMode.rawValue, forKey: Keys.scrollDistanceMode) } }
    var scrollLines: Int { didSet { defaults.set(scrollLines, forKey: Keys.scrollLines) } }
    var scrollPixels: Int { didSet { defaults.set(scrollPixels, forKey: Keys.scrollPixels) } }

    var scrollConfiguration: ScrollConfiguration {
        let distance: ScrollDistance = switch scrollDistanceMode {
        case .system: .system
        case .lines: .lines(scrollLines)
        case .pixels: .pixels(scrollPixels)
        }
        return ScrollConfiguration(
            reverse: reversesMouseScroll, precise: scrollsPrecisely, swift: scrollsSwiftly, zoom: zoomsWithScroll,
            distance: distance)
    }

    /// Small keyboard behaviors, each switched on by itself.
    var enabledTweaks: Set<Tweak> {
        didSet { defaults.set(enabledTweaks.map(\.rawValue).sorted(), forKey: Keys.enabledTweaks) }
    }

    func binding(for tweak: Tweak) -> Bool {
        enabledTweaks.contains(tweak)
    }

    func setTweak(_ tweak: Tweak, on: Bool) {
        if on { enabledTweaks.insert(tweak) } else { enabledTweaks.remove(tweak) }
    }

    var cleaningDuration: CleaningDuration {
        didSet { defaults.set(cleaningDuration.rawValue, forKey: Keys.cleaningDuration) }
    }
    var cleaningShortcut: Shortcut { didSet { store(cleaningShortcut, forKey: Keys.cleaningShortcut) } }
    var cleaningLocksPointer: Bool { didSet { defaults.set(cleaningLocksPointer, forKey: Keys.cleaningLocksPointer) } }

    /// Every feature's shortcut, so that no two can be the same.
    var allShortcuts: [Shortcut] {
        [colorShortcut, clipboardShortcut, keepAwakeShortcut, cleaningShortcut]
    }

    /// Whether giving a feature `candidate` in place of `current` would clash with another one.
    /// Works by keys, not labels, and still sees a clash that's already saved.
    func isShortcutTaken(_ candidate: Shortcut, replacing current: Shortcut) -> Bool {
        func same(_ a: Shortcut, _ b: Shortcut) -> Bool { a.keyCode == b.keyCode && a.modifiers == b.modifiers }
        let users = allShortcuts.filter { same($0, candidate) }.count
        return users > (same(candidate, current) ? 1 : 0)
    }

    /// The shortcut field that's waiting for keys. Global hotkeys are released meanwhile. Not saved.
    var activeRecorder: UUID?
    var isRecordingShortcut: Bool { activeRecorder != nil }

    /// The menu bar half of `appVisibility`, for `MenuBarExtra(isInserted:)`. Removing the icon
    /// by ⌘-dragging it out of the menu bar sets this to `false`.
    var showsMenuBar: Bool {
        get { appVisibility.showsMenuBar }
        set { appVisibility = AppVisibility(menuBar: newValue, dock: appVisibility.showsDock) }
    }

    /// Keychain Access and Passwords. Others can be added in Settings.
    static let defaultDisabledApps = ["com.apple.keychainaccess", "com.apple.Passwords"]

    static let defaultColorShortcut = Shortcut.controlOptionCommand(keyCode: 8, label: "C")
    static let defaultClipboardShortcut = Shortcut.controlOptionCommand(keyCode: 9, label: "V")

    static let defaultKeepAwakeShortcut = Shortcut.controlOptionCommand(keyCode: 40, label: "K")

    static let defaultCleaningShortcut = Shortcut.controlOptionCommand(keyCode: 37, label: "L")

    private static func option<T: RawRepresentable<String>>(_ defaults: UserDefaults, _ key: String, default value: T) -> T {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? value
    }

    private static func decoded<T: Decodable>(_ defaults: UserDefaults, _ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private static func clamped(_ value: Int?, _ range: ClosedRange<Int>, default fallback: Int) -> Int {
        value.map { min(max($0, range.lowerBound), range.upperBound) } ?? fallback
    }

    private func store<T: Encodable>(_ value: T, forKey key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appVisibility = Self.option(defaults, Keys.appVisibility, default: .menuBar)
        hyperEnabled = defaults.bool(forKey: Keys.hyperEnabled)
        hyperSource = Self.option(defaults, Keys.hyperSource, default: .capsLock)
        hyperModifiers = defaults.stringArray(forKey: Keys.hyperModifiers)
            .map { Set($0.compactMap(HyperModifier.init(rawValue:))) } ?? Set(HyperModifier.allCases)
        hyperTapAction = Self.option(defaults, Keys.hyperTapAction, default: .escape)
        colorFormat = Self.option(defaults, Keys.colorFormat, default: .hex)
        recentColors = Self.decoded(defaults, Keys.recentColors) ?? []
        colorShortcut = Self.decoded(defaults, Keys.colorShortcut) ?? Self.defaultColorShortcut
        clipboardEnabled = defaults.bool(forKey: Keys.clipboardEnabled)
        cleansLinks = defaults.bool(forKey: Keys.cleansLinks)
        disabledApps = defaults.stringArray(forKey: Keys.disabledApps) ?? Self.defaultDisabledApps
        clipboardRetention = Self.option(defaults, Keys.clipboardRetention, default: .week)
        clipboardShortcut = Self.decoded(defaults, Keys.clipboardShortcut) ?? Self.defaultClipboardShortcut
        keepAwakeDuration = Self.option(defaults, Keys.keepAwakeDuration, default: .indefinitely)
        keepAwakeShortcut = Self.decoded(defaults, Keys.keepAwakeShortcut) ?? Self.defaultKeepAwakeShortcut
        keepsScreenOn = defaults.object(forKey: Keys.keepsScreenOn) as? Bool ?? true
        keepAwakeAtLaunch = defaults.bool(forKey: Keys.keepAwakeAtLaunch)
        stopsOnLowBattery = defaults.object(forKey: Keys.stopsOnLowBattery) as? Bool ?? true
        colorsMenuBarIcon = defaults.object(forKey: Keys.colorsMenuBarIcon) as? Bool ?? true
        reversesMouseScroll = defaults.bool(forKey: Keys.reversesMouseScroll)
        scrollsPrecisely = defaults.bool(forKey: Keys.scrollsPrecisely)
        scrollsSwiftly = defaults.bool(forKey: Keys.scrollsSwiftly)
        zoomsWithScroll = defaults.bool(forKey: Keys.zoomsWithScroll)
        scrollDistanceMode = Self.option(defaults, Keys.scrollDistanceMode, default: .system)
        scrollLines = Self.clamped(defaults.object(forKey: Keys.scrollLines) as? Int,
                                   ScrollDistance.linesRange, default: ScrollDistance.defaultLines)
        scrollPixels = Self.clamped(defaults.object(forKey: Keys.scrollPixels) as? Int,
                                    ScrollDistance.pixelsRange, default: ScrollDistance.defaultPixels)
        enabledTweaks = Set((defaults.stringArray(forKey: Keys.enabledTweaks) ?? []).compactMap(Tweak.init(rawValue:)))
        cleaningDuration = Self.option(defaults, Keys.cleaningDuration, default: .minute)
        cleaningShortcut = Self.decoded(defaults, Keys.cleaningShortcut) ?? Self.defaultCleaningShortcut
        cleaningLocksPointer = defaults.bool(forKey: Keys.cleaningLocksPointer)
    }

    private enum Keys {
        static let appVisibility = "appVisibility"
        static let hyperEnabled = "hyperEnabled"
        static let hyperSource = "hyperSource"
        static let hyperModifiers = "hyperModifiers"
        static let hyperTapAction = "hyperTapAction"
        static let colorFormat = "colorFormat"
        static let recentColors = "recentColors"
        static let colorShortcut = "colorShortcut"
        static let clipboardEnabled = "clipboardEnabled"
        static let cleansLinks = "cleansLinks"
        static let disabledApps = "disabledApps"
        static let clipboardRetention = "clipboardRetention"
        static let clipboardShortcut = "clipboardShortcut"
        static let keepAwakeDuration = "keepAwakeDuration"
        static let keepAwakeShortcut = "keepAwakeShortcut"
        static let keepsScreenOn = "keepsScreenOn"
        static let keepAwakeAtLaunch = "keepAwakeAtLaunch"
        static let stopsOnLowBattery = "stopsOnLowBattery"
        static let colorsMenuBarIcon = "colorsMenuBarIcon"
        static let reversesMouseScroll = "reversesMouseScroll"
        static let scrollsPrecisely = "scrollsPrecisely"
        static let scrollsSwiftly = "scrollsSwiftly"
        static let zoomsWithScroll = "zoomsWithScroll"
        static let scrollDistanceMode = "scrollDistanceMode"
        static let scrollLines = "scrollLines"
        static let scrollPixels = "scrollPixels"
        static let enabledTweaks = "enabledTweaks"
        static let cleaningDuration = "cleaningDuration"
        static let cleaningShortcut = "cleaningShortcut"
        static let cleaningLocksPointer = "cleaningLocksPointer"
    }
}
