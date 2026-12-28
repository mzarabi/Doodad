import SwiftUI

struct KeepAwakeSettingsView: View {
    @Bindable var preferences: Preferences
    let keepAwake: KeepAwakeController

    private var isOn: Binding<Bool> {
        Binding {
            keepAwake.isOn
        } set: { on in
            if on { keepAwake.start(preferences.keepAwakeDuration) } else { keepAwake.stop() }
        }
    }

    /// Changing the length while it's on restarts the run, so the menu and this page agree.
    private var duration: Binding<KeepAwakeDuration> {
        Binding {
            preferences.keepAwakeDuration
        } set: { duration in
            preferences.keepAwakeDuration = duration
            if keepAwake.isOn { keepAwake.start(duration) }
        }
    }

    private var status: String? {
        if let endsAt = keepAwake.endsAt { return "On until \(endsAt.formatted(date: .omitted, time: .shortened))." }
        return keepAwake.message
    }

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Keep awake") {
                SettingsRow(.keepAwake, subtitle: status) {
                    SettingsSwitch(isOn: isOn)
                }
                SettingsRow(.keepAwakeDuration) {
                    Picker("", selection: duration) {
                        ForEach(KeepAwakeDuration.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.keepAwakeShortcut) {
                    ShortcutRecorder(
                        preferences: preferences,
                        shortcut: $preferences.keepAwakeShortcut,
                        defaultValue: Preferences.defaultKeepAwakeShortcut)
                }
            }

            SettingsSection(title: "Behavior") {
                SettingsRow(.keepsScreenOn) {
                    SettingsSwitch(isOn: $preferences.keepsScreenOn)
                }
                SettingsRow(.keepAwakeAtLaunch) {
                    SettingsSwitch(isOn: $preferences.keepAwakeAtLaunch)
                }
                SettingsRow(.stopsOnLowBattery) {
                    SettingsSwitch(isOn: $preferences.stopsOnLowBattery)
                }
                SettingsRow(.colorsMenuBarIcon) {
                    SettingsSwitch(isOn: $preferences.colorsMenuBarIcon)
                }
            }
        }
    }
}
