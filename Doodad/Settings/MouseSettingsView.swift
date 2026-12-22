import SwiftUI

struct MouseSettingsView: View {
    @Bindable var preferences: Preferences
    let access: AccessMonitor
    @State private var macOSZoomsOnScroll = MacOSZoom.zoomsOnScroll

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Scrolling") {
                SettingsRow(.reversesMouseScroll) {
                    SettingsSwitch(isOn: $preferences.reversesMouseScroll)
                }
                if preferences.scrollConfiguration.isActive && !access.isTrusted {
                    AccessibilityRow(access: access)
                }
            }

            SettingsSection(title: "Distance") {
                SettingsRow(.scrollDistanceMode) {
                    Picker("", selection: $preferences.scrollDistanceMode) {
                        ForEach(ScrollDistanceMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                switch preferences.scrollDistanceMode {
                case .system:
                    EmptyView()
                case .lines:
                    SettingsRow(.scrollLines) {
                        SettingsSlider(
                            value: Self.binding($preferences.scrollLines), range: Self.range(ScrollDistance.linesRange), step: 1
                        ) { Text(preferences.scrollLines == 1 ? "1 line" : "\(preferences.scrollLines) lines") }
                    }
                case .pixels:
                    SettingsRow(.scrollPixels) {
                        SettingsSlider(
                            value: Self.binding($preferences.scrollPixels), range: Self.range(ScrollDistance.pixelsRange), step: 10
                        ) { Text("\(preferences.scrollPixels) px") }
                    }
                }
            }

            SettingsSection(title: "Scroll modifiers") {
                SettingsRow(.scrollsPrecisely) { SettingsSwitch(isOn: $preferences.scrollsPrecisely) }
                SettingsRow(.scrollsSwiftly) { SettingsSwitch(isOn: $preferences.scrollsSwiftly) }
                SettingsRow(.zoomsWithScroll) { SettingsSwitch(isOn: $preferences.zoomsWithScroll) }
            }

            if preferences.scrollsSwiftly && macOSZoomsOnScroll {
                VStack(alignment: .leading, spacing: 8) {
                    Callout(
                        "macOS Zoom is set to zoom the screen when you hold ⌃ and scroll, and Doodad can't stop it. "
                            + "Turn off “Use scroll gesture with modifier keys to zoom” under Accessibility › Zoom.")
                    if let url = MacOSZoom.settingsURL {
                        Button("Open Accessibility Settings") { NSWorkspace.shared.open(url) }
                    }
                }
            }
        }
        // Coming back from System Settings, so the notice goes away once it's been turned off.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            macOSZoomsOnScroll = MacOSZoom.zoomsOnScroll
        }
    }

    private static func binding(_ value: Binding<Int>) -> Binding<Double> {
        Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0) })
    }

    private static func range(_ range: ClosedRange<Int>) -> ClosedRange<Double> {
        Double(range.lowerBound)...Double(range.upperBound)
    }
}
