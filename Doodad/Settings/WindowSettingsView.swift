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
                SettingsRow(.windowsRepeatAction) {
                    Picker("", selection: $preferences.windowsRepeatAction) {
                        ForEach(RepeatAction.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                if preferences.windowsEnabled && !access.isTrusted {
                    AccessibilityRow(access: access)
                }
            }

            SettingsSection(title: "Move and resize") {
                SettingsRow(.pointerDrag) {
                    SettingsSwitch(isOn: $preferences.pointerDragEnabled)
                }
                SettingsRow(.pointerMove) { modifiers(for: .move) }
                SettingsRow(.pointerResize) { modifiers(for: .resize) }
                SettingsRow(.pointerResizeMode) {
                    Picker("", selection: $preferences.pointerResizeMode) {
                        ForEach(ResizeMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                if preferences.pointerDragEnabled && !access.isTrusted {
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

    private func modifiers(for mode: DragMode) -> some View {
        let selected = mode == .move ? preferences.pointerMoveModifiers : preferences.pointerResizeModifiers
        return HStack(spacing: 6) {
            ForEach(DragModifier.allCases) { modifier in
                Toggle(modifier.symbol, isOn: Binding {
                    selected.contains(modifier)
                } set: { _ in
                    preferences.toggle(modifier, for: mode)
                })
                .toggleStyle(.button)
                .help(modifier == .function ? "fn" : modifier.rawValue.capitalized)
            }
        }
    }
}
