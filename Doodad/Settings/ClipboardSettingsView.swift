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
                SettingsRow(.clipboardRetention) {
                    Picker("", selection: $preferences.clipboardRetention) {
                        ForEach(ClipboardRetention.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.clipboardShortcut) {
                    ShortcutRecorder(
                        preferences: preferences,
                        shortcut: $preferences.clipboardShortcut,
                        defaultValue: Preferences.defaultClipboardShortcut,
                        others: [preferences.colorShortcut, preferences.keepAwakeShortcut])
                }
                SettingsRow(.clipboardClear) {
                    Button("Clear") { clipboard.clear() }
                        .disabled(clipboard.items.isEmpty && !clipboard.isLocked)
                }
            }
            if clipboard.isLocked {
                ErrorLabel(message: "The saved history can't be unlocked. Reopen Doodad, or press Clear to start over.")
            }
            DisabledAppsSection(preferences: preferences)
            if preferences.clipboardEnabled && clipboard.isBlocked {
                ErrorLabel(message: "New copies aren't recorded. Allow Doodad under Privacy & Security › Paste from Other Apps.")
            }
        }
    }
}
