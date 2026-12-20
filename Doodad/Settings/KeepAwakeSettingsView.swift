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
                    Picker("", selection: $preferences.keepAwakeDuration) {
                        ForEach(KeepAwakeDuration.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.keepAwakeShortcut) {
                    ShortcutRecorder(
                        preferences: preferences,
                        shortcut: $preferences.keepAwakeShortcut,
                        defaultValue: Preferences.defaultKeepAwakeShortcut,
                        others: [preferences.colorShortcut, preferences.clipboardShortcut])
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
