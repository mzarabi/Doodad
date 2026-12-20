import SwiftUI

struct HyperKeySettingsView: View {
    @Bindable var preferences: Preferences
    let access: AccessMonitor

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Hyper key") {
                SettingsRow(.hyperEnabled) {
                    SettingsSwitch(isOn: $preferences.hyperEnabled)
                }
                if preferences.hyperEnabled && !access.isTrusted {
                    AccessibilityRow(access: access)
                }
            }

            SettingsSection {
                SettingsRow(.hyperSource, subtitle: sourceWarning) {
                    Picker("", selection: $preferences.hyperSource) {
                        ForEach(HyperKeySource.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.hyperModifiers) {
                    HStack(spacing: 6) {
                        ForEach(HyperModifier.allCases) { modifier in
                            Toggle(modifier.symbol, isOn: binding(for: modifier))
                                .toggleStyle(.button)
                                .help(modifier.rawValue.capitalized)
                        }
                    }
                }
                SettingsRow(.hyperTap) {
                    Picker("", selection: $preferences.hyperTapAction) {
                        Text("Nothing").tag(HyperTapAction.nothing)
                        Text("Escape").tag(HyperTapAction.escape)
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
        }
    }

    /// LeadKey's leader stops working if the same key is remapped here.
    private var sourceWarning: String? {
        let leader = UserDefaults(suiteName: "dev.zarabi.LeadKey")?.string(forKey: "modifierKey")
        guard leader == preferences.hyperSource.rawValue else { return nil }
        return "This is LeadKey's leader key, which will stop working while the hyper key is on."
    }

    private func binding(for modifier: HyperModifier) -> Binding<Bool> {
        Binding {
            preferences.hyperModifiers.contains(modifier)
        } set: { isOn in
            if isOn {
                preferences.hyperModifiers.insert(modifier)
            } else if preferences.hyperModifiers.count > 1 {
                preferences.hyperModifiers.remove(modifier)
            }
        }
    }
}
