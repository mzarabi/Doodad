import SwiftUI

struct WindowSettingsView: View {
    @Bindable var preferences: Preferences
    let access: AccessMonitor

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Window management") {
                SettingsRow(.windowsEnabled) {
                    SettingsSwitch(isOn: $preferences.windowsEnabled)
                }
                SettingsRow(.windowsCycleSizes) {
                    SettingsSwitch(isOn: $preferences.windowsCycleSizes)
                }
                if preferences.windowsEnabled && !access.isTrusted {
                    AccessibilityRow(access: access)
                }
            }

            SettingsSection(title: "Shortcuts") {
                ForEach(WindowAction.allCases) { action in
                    SettingsRow(.windowShortcut(action)) {
                        ShortcutRecorder(
                            preferences: preferences,
                            shortcut: $preferences[windowShortcut: action],
                            defaultValue: action.defaultShortcut)
                    }
                }
            }
        }
    }
}
