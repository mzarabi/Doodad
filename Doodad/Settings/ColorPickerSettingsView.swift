import SwiftUI

struct ColorPickerSettingsView: View {
    @Bindable var preferences: Preferences
    let picker: ColorPickerController

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Picker") {
                SettingsRow(.colorPick) {
                    Button("Pick Color") { picker.pick() }
                }
                SettingsRow(.colorShortcut) {
                    ShortcutRecorder(
                        preferences: preferences,
                        shortcut: $preferences.colorShortcut,
                        defaultValue: Preferences.defaultColorShortcut,
                        others: [preferences.clipboardShortcut, preferences.keepAwakeShortcut])
                }
                SettingsRow(.colorFormat) {
                    Picker("", selection: $preferences.colorFormat) {
                        ForEach(ColorFormat.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }

            SettingsSection(title: "Recent") {
                SettingsRow(
                    .recentColors,
                    subtitle: preferences.recentColors.isEmpty ? "None yet." : "Click one to copy it."
                ) {
                    HStack(spacing: 6) {
                        ForEach(preferences.recentColors, id: \.self) { color in
                            swatch(color)
                        }
                    }
                }
            }
        }
    }

    private func swatch(_ color: PickedColor) -> some View {
        let label = preferences.colorFormat.string(for: color)
        return Button { picker.copy(color) } label: {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(
                    .sRGB, red: Double(color.red) / 255, green: Double(color.green) / 255,
                    blue: Double(color.blue) / 255))
                .frame(width: 24, height: 24)
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.quaternary))
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}
