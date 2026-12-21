import SwiftUI

struct CleaningSettingsView: View {
    @Bindable var preferences: Preferences
    let cleaning: CleaningController
    let access: AccessMonitor

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Cleaning mode") {
                SettingsRow(.cleaningStart) {
                    Button("Lock Keyboard") { cleaning.start() }
                }
                SettingsRow(.cleaningDuration) {
                    Picker("", selection: $preferences.cleaningDuration) {
                        ForEach(CleaningDuration.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.cleaningShortcut) {
                    ShortcutRecorder(
                        preferences: preferences,
                        shortcut: $preferences.cleaningShortcut,
                        defaultValue: Preferences.defaultCleaningShortcut)
                }
                SettingsRow(.cleaningLocksPointer) {
                    SettingsSwitch(isOn: $preferences.cleaningLocksPointer)
                }
                if !access.isTrusted {
                    AccessibilityRow(access: access)
                }
            }
        }
        .onAppear { access.refresh() }
    }
}
