import SwiftUI

struct IndicatorSettingsView: View {
    let liveActivity: LiveActivityController

    /// What one line of the list shows.
    private struct Row: Identifiable {
        let id: String
        let name: String
        let icon: NSImage
    }

    /// The apps macOS is tracking, plus any it has hidden that aren't active right now.
    private var rows: [Row] {
        var rows = liveActivity.clients.map { client in
            Row(id: client.id, name: client.name, icon: icon(for: client))
        }
        for id in liveActivity.hidden where !rows.contains(where: { $0.id == id }) {
            let app = InstalledApp(bundleID: id)
            rows.append(Row(id: id, name: app?.name ?? id, icon: app?.icon ?? Self.genericIcon))
        }
        return rows.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func icon(for client: LiveActivityClient) -> NSImage {
        if let path = client.path { return NSWorkspace.shared.icon(forFile: path) }
        return InstalledApp(bundleID: client.id)?.icon ?? Self.genericIcon
    }

    private static var genericIcon: NSImage { NSWorkspace.shared.icon(for: .application) }

    private func isHidden(_ id: String) -> Binding<Bool> {
        Binding {
            liveActivity.hidden.contains(id)
        } set: { hide in
            liveActivity.setHidden(hide, ids: [id])
        }
    }

    private var accessExplanation: String {
        let file = "“com.apple.universalaccess.plist”"
        let use = "Doodad uses that access only to read which apps macOS is tracking and to save which ones you hide. "
            + "It can't open anything else with it, and nothing from the file is sent anywhere."
        switch liveActivity.access {
        case .allowed:
            return "Doodad can change one file, \(file), where macOS keeps this setting. " + use
        case .needed:
            return "To save your choices, Doodad needs to be allowed to change one file, \(file), "
                + "where macOS keeps this setting. Click Allow…, select that file in the window that opens, "
                + "then click Allow. " + use + " You only do this once."
        case .unknown:
            return "Checking whether Doodad can save your choices…"
        }
    }

    @ViewBuilder private var accessControl: some View {
        switch liveActivity.access {
        case .allowed:
            Label("Allowed", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .needed:
            Button("Allow…") { liveActivity.requestAccess() }
        case .unknown:
            EmptyView()
        }
    }

    var body: some View {
        SettingsPage {
            VStack(alignment: .leading, spacing: 12) {
                Callout(
                    "macOS 27.3 shows a small indicator in the menu bar listing every app that watches your keyboard or mouse. "
                        + "Switch on the apps you trust and they stop bringing it up. "
                        + "Any other app still does, so you'd notice one you didn't expect.")
                SettingsSection(title: "Access") {
                    SettingsRow(.indicatorAccess) { accessControl }
                }
                Callout(accessExplanation)
            }
            SettingsSection {
                SettingsRow(.indicatorApps) {
                    Button {
                        liveActivity.setHidden(true, ids: AppPicker.chooseBundleIDs())
                    } label: {
                        Image(systemName: "plus")
                    }
                    .help("Add an application")
                    .accessibilityLabel("Add an application")
                }
                ForEach(rows) { row in
                    HStack(spacing: 10) {
                        Image(nsImage: row.icon)
                            .resizable()
                            .frame(width: 22, height: 22)
                        Text(row.name).lineLimit(1)
                        Spacer(minLength: 12)
                        SettingsSwitch(isOn: isHidden(row.id))
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                    .containerValue(\.settingsItem, .indicatorApps)
                }
            }
            Callout("Hidden apps are still counted, and a small menu bar item always stays.")
            if let message = liveActivity.message {
                ErrorLabel(message: message)
            }
        }
        .task {
            liveActivity.refreshAccess()
            while !Task.isCancelled {
                liveActivity.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}

/// Grey explanatory text that lines up with the section titles.
private struct Callout: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}
