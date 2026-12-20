import SwiftUI

@main
struct DoodadApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        @Bindable var preferences = appDelegate.model.preferences

        MenuBarExtra(isInserted: $preferences.showsMenuBar) {
            MenuContent(model: appDelegate.model)
        } label: {
            MenuBarLabel(model: appDelegate.model)
        }
    }
}

private struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        if model.needsPermission {
            Image(systemName: "exclamationmark.triangle")
        } else if model.keepAwake.isOn && model.preferences.colorsMenuBarIcon {
            Image("MenuBarIconAwake")
        } else {
            Image("MenuBarIcon")
        }
    }
}

private struct MenuContent: View {
    let model: AppModel

    var body: some View {
        if model.needsPermission {
            Button("Allow Accessibility…", systemImage: "exclamationmark.triangle") {
                model.access.requestAccess()
            }
            Divider()
        }

        Button("Pick Color") { model.colorPicker.pick() }
        Button("Clipboard History") { model.clipboard.showPanel() }
            .disabled(!model.preferences.clipboardEnabled)
        KeepAwakeMenu(keepAwake: model.keepAwake)
        Button("Settings…") { model.showSettings() }
            .keyboardShortcut(",")

        Divider()

        Button("Quit Doodad") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

private struct KeepAwakeMenu: View {
    let keepAwake: KeepAwakeController

    var body: some View {
        Menu("Keep Awake") {
            ForEach(KeepAwakeDuration.allCases) { duration in
                Toggle(duration.title, isOn: Binding {
                    keepAwake.active == duration
                } set: { on in
                    if on { keepAwake.start(duration) } else { keepAwake.stop() }
                })
            }
            Divider()
            if let endsAt = keepAwake.endsAt {
                Text("On until \(endsAt.formatted(date: .omitted, time: .shortened))")
            } else if let message = keepAwake.message {
                Text(message)
            }
            Button("Turn Off") { keepAwake.stop() }
                .disabled(!keepAwake.isOn)
        }
    }
}
