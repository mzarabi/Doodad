import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var preferences: Preferences
    let access: AccessMonitor
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Permission") {
                AccessibilityRow(access: access)
            }

            SettingsSection(title: "Startup") {
                SettingsRow(.launchAtLogin, subtitle: loginItemError) {
                    SettingsSwitch(isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                }
                SettingsRow(
                    .appVisibility,
                    subtitle: preferences.appVisibility == .hidden
                        ? "Reopen Doodad from Finder to get back here." : nil
                ) {
                    Picker("", selection: $preferences.appVisibility) {
                        ForEach(AppVisibility.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
        }
        .onAppear { access.refresh() }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

struct AccessibilityRow: View {
    let access: AccessMonitor

    var body: some View {
        SettingsRow(
            .permission,
            subtitle: access.isTrusted
                ? nil : "Needed for the hyper key, mouse scrolling, keyboard tweaks and cleaning mode. Still stuck? Reopen Doodad."
        ) {
            if access.isTrusted {
                Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Grant Access…") { access.requestAccess() }
            }
        }
    }
}
