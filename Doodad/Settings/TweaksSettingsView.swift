import SwiftUI

struct TweaksSettingsView: View {
    @Bindable var preferences: Preferences
    let access: AccessMonitor

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Finder") {
                row(.cutFiles, .cutFiles)
                row(.trashWithDelete, .trashWithDelete)
            }
            SettingsSection(title: "Apps") {
                row(.confirmQuit, .confirmQuit)
            }
            if !preferences.enabledTweaks.isEmpty && !access.isTrusted {
                SettingsSection {
                    AccessibilityRow(access: access)
                }
            }
        }
        .onAppear { access.refresh() }
    }

    private func row(_ item: SettingsItem, _ tweak: Tweak) -> some View {
        SettingsRow(item) {
            SettingsSwitch(isOn: Binding(
                get: { preferences.binding(for: tweak) },
                set: { preferences.setTweak(tweak, on: $0) }))
        }
    }
}
