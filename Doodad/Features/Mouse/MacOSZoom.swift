import Foundation

/// macOS's own Accessibility Zoom can zoom the screen when you hold a key and scroll.
enum MacOSZoom {
    /// Whether that gesture is switched on. It acts on the held key itself, so Doodad can't stop it.
    static var zoomsOnScroll: Bool {
        CFPreferencesCopyAppValue(
            "closeViewScrollWheelToggle" as CFString, "com.apple.universalaccess" as CFString) as? Bool ?? false
    }

    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension")
}
