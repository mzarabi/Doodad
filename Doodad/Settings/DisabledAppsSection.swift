import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The apps whose copies are never recorded, with a button to add more.
struct DisabledAppsSection: View {
    @Bindable var preferences: Preferences

    /// Apps that aren't installed stay blocked, but there's nothing to show for them.
    private var apps: [InstalledApp] {
        preferences.disabledApps.compactMap(InstalledApp.init(bundleID:))
    }

    var body: some View {
        SettingsSection {
            SettingsRow(.disabledApps) {
                Button(action: choose) {
                    Image(systemName: "plus")
                }
                .help("Add an application")
                .accessibilityLabel("Add an application")
            }
            ForEach(apps) { app in
                HStack(spacing: 10) {
                    Image(nsImage: app.icon)
                        .resizable()
                        .frame(width: 22, height: 22)
                    Text(app.name).lineLimit(1)
                    Spacer(minLength: 12)
                    Button {
                        preferences.disabledApps.removeAll { $0 == app.id }
                    } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Remove \(app.name)")
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                .containerValue(\.settingsItem, .disabledApps)
            }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.title = "Choose apps"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(filePath: "/Applications")
        guard panel.runModal() == .OK else { return }
        for id in panel.urls.compactMap({ Bundle(url: $0)?.bundleIdentifier }) where !preferences.disabledApps.contains(id) {
            preferences.disabledApps.append(id)
        }
    }
}

private struct InstalledApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage

    init?(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        id = bundleID
        name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        icon = NSWorkspace.shared.icon(forFile: url.path)
    }
}
