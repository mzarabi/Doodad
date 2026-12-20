import SwiftUI

struct ClipboardSettingsView: View {
    @Bindable var preferences: Preferences
    let clipboard: ClipboardController

    var body: some View {
        SettingsPage {
            SettingsSection(title: "History") {
                SettingsRow(.clipboardEnabled) {
                    SettingsSwitch(isOn: $preferences.clipboardEnabled)
                }
                SettingsRow(.clipboardShortcut) {
                    ShortcutRecorder(
                        preferences: preferences,
                        shortcut: $preferences.clipboardShortcut,
                        defaultValue: Preferences.defaultClipboardShortcut,
                        other: preferences.colorShortcut)
                }
                SettingsRow(.clipboardClear) {
                    Button("Clear") { clipboard.clear() }
                        .disabled(clipboard.history.items.isEmpty)
                }
            }
            if preferences.clipboardEnabled && clipboard.isBlocked {
                ErrorLabel(message: "New copies aren't recorded. Allow Doodad under Privacy & Security › Paste from Other Apps.")
            }
        }
    }
}
