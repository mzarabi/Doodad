import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A list of apps kept as bundle IDs, with a button to add more.
struct AppListSection: View {
    let item: SettingsItem
    @Binding var bundleIDs: [String]

    /// Apps that aren't installed stay in the list, but there's nothing to show for them.
    private var apps: [InstalledApp] {
        bundleIDs.compactMap(InstalledApp.init(bundleID:))
    }

    var body: some View {
        SettingsSection {
            SettingsRow(item) {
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
                        bundleIDs.removeAll { $0 == app.id }
                    } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Remove \(app.name)")
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                .containerValue(\.settingsItem, item)
            }
        }
    }

    private func choose() {
        for id in AppPicker.chooseBundleIDs() where !bundleIDs.contains(id) { bundleIDs.append(id) }
    }
}

enum AppPicker {
    /// Asks for apps and returns their bundle IDs. Apps inside other apps, like login item helpers, can be chosen too.
    static func chooseBundleIDs() -> [String] {
        let panel = NSOpenPanel()
        panel.title = "Choose apps"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(filePath: "/Applications")
        guard panel.runModal() == .OK else { return [] }
        return panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
    }
}

struct InstalledApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage

    init?(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        self.init(id: bundleID, url: url)
    }

    init(id: String, url: URL) {
        self.id = id
        name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        icon = NSWorkspace.shared.icon(forFile: url.path)
    }
}
