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
        Button("Settings…") { model.showSettings() }
            .keyboardShortcut(",")

        Divider()

        Button("Quit Doodad") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
