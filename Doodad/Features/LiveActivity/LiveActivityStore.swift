import AppKit
import Foundation
import notify

/// Where macOS keeps the apps whose "accessing keyboard and mouse" Live Activity is hidden.
nonisolated protocol LiveActivityStore: Sendable {
    /// The saved list of hidden apps, or `nil` when it can't be read. A missing list is empty.
    func hiddenClients() -> [String]?
    /// Hides or shows the apps, then returns the list as saved afterwards (`nil` if it can't be read).
    /// Nothing is written when the current list can't be read. A change macOS refuses shows in the result.
    func setHidden(_ hidden: Bool, ids: [String]) -> [String]?
    /// Whether macOS accepts writes from this app.
    func canWrite() -> Bool
    /// The apps macOS has seen using the keyboard or mouse recently, which is what the indicator lists.
    func detectedClients() -> [LiveActivityClient]
}

/// An app macOS tracks for the indicator.
nonisolated struct LiveActivityClient: Identifiable, Equatable, Sendable, Codable {
    /// The bundle ID, or the path for an app without one. This is what the hidden list stores.
    let id: String
    var name: String
    var path: String?

    /// Finds an installed app by bundle ID. macOS's own lookup doesn't know helper apps that live inside
    /// another app's `LoginItems` folder, so those are searched for too. `nil` when nothing matches.
    static func locate(bundleID: String, in roots: [String] = ["/Applications", NSHomeDirectory() + "/Applications"]) -> LiveActivityClient? {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) ?? helperURL(bundleID, in: roots)
        guard let url else { return nil }
        return LiveActivityClient(id: bundleID, name: url.deletingPathExtension().lastPathComponent, path: url.path)
    }

    private static func helperURL(_ bundleID: String, in roots: [String]) -> URL? {
        let files = FileManager.default
        for root in roots {
            for app in (try? files.contentsOfDirectory(atPath: root)) ?? [] where app.hasSuffix(".app") {
                let folder = "\(root)/\(app)/Contents/Library/LoginItems"
                for item in (try? files.contentsOfDirectory(atPath: folder)) ?? [] where item.hasSuffix(".app") {
                    let url = URL(filePath: "\(folder)/\(item)")
                    if Bundle(url: url)?.bundleIdentifier == bundleID { return url }
                }
            }
        }
        return nil
    }

    /// `bundle:com.example.App` and `path:/some/App` both become the part after the colon.
    static func normalized(_ identityKey: String) -> String {
        for prefix in ["bundle:", "path:"] where identityKey.hasPrefix(prefix) {
            return String(identityKey.dropFirst(prefix.count))
        }
        return identityKey
    }

    /// Reads the saved "display in use" state, a property list stored as data, sorted by name.
    static func parse(_ state: Data?) -> [LiveActivityClient] {
        guard let state,
              let plist = try? PropertyListSerialization.propertyList(from: state, format: nil) as? [String: Any],
              let entries = plist["clients"] as? [[String: Any]]
        else { return [] }
        var seen = Set<String>()
        var clients: [LiveActivityClient] = []
        for entry in entries {
            guard let client = entry["client"] as? [String: Any],
                  let key = client["identityKey"] as? String else { continue }
            let id = normalized(key)
            guard !id.isEmpty, seen.insert(id).inserted else { continue }
            let path = client["bundlePath"] as? String
            let name = (client["displayName"] as? String) ?? URL(filePath: path ?? id).deletingPathExtension().lastPathComponent
            clients.append(LiveActivityClient(id: id, name: name, path: path))
        }
        return clients.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

nonisolated enum LiveActivityList {
    /// `current` without repeats, with `ids` added at the end (hidden) or taken out (shown).
    static func updated(_ current: [String], ids: [String], hidden: Bool) -> [String] {
        var seen = Set<String>()
        let unique = current.filter { seen.insert($0).inserted }
        if hidden { return unique + ids.filter { seen.insert($0).inserted } }
        let removing = Set(ids)
        return unique.filter { !removing.contains($0) }
    }

    /// The indicator and its private setting arrived in macOS 27.3.
    static func isSupported(version: OperatingSystemVersion, hasSymbols: Bool) -> Bool {
        let current = (version.majorVersion, version.minorVersion)
        return hasSymbols && current >= (27, 3)
    }
}

/// The real thing. Uses the private setter in libAccessibility, and falls back to `defaults` when
/// macOS 27.3 turns the in-process write down without an error.
nonisolated struct SystemLiveActivityStore: LiveActivityStore {
    private static let domain = "com.apple.universalaccess"
    private static let listKey = "APIUsageLiveActivityHiddenClients"
    private static let probeKey = "DoodadAccessCheck"
    private static let changedNotification = "com.apple.accessibility.api-usage.live-activity-hidden-clients.changed"

    private typealias Setter = @convention(c) (CFString, Bool) -> Bool

    private static let setter: Setter? = {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY),
              let symbol = dlsym(library, "_AXAPIUsageSetLiveActivityHiddenForClient")
        else { return nil }
        return unsafeBitCast(symbol, to: Setter.self)
    }()

    static var isSupported: Bool {
        LiveActivityList.isSupported(
            version: ProcessInfo.processInfo.operatingSystemVersion, hasSymbols: setter != nil)
    }

    /// The saved settings. Another process asks cfprefsd, so this is what is really on disk, not this process's cache.
    private static func savedSettings() -> [String: Any]? {
        guard let data = defaults(["export", domain, "-"]) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }

    func hiddenClients() -> [String]? {
        guard let plist = Self.savedSettings() else { return nil }
        guard let value = plist[Self.listKey] else { return [] }
        return value as? [String]
    }

    func setHidden(_ hidden: Bool, ids: [String]) -> [String]? {
        // A bundle ID that starts with a dash would be read as an option by `defaults`.
        let ids = ids.filter { !$0.isEmpty && !$0.hasPrefix("-") }
        guard let before = hiddenClients() else { return nil }
        let pending = ids.filter { before.contains($0) != hidden }
        guard !pending.isEmpty else { return before }

        if let setter = Self.setter {
            for id in pending { _ = setter(id as CFString, hidden) }
        }
        guard let after = hiddenClients() else { return nil }
        let unsaved = pending.filter { after.contains($0) != hidden }
        guard !unsaved.isEmpty else { return after }

        let list = LiveActivityList.updated(after, ids: unsaved, hidden: hidden)
        if Self.defaults(["write", Self.domain, Self.listKey, "-array"] + list) != nil {
            notify_post(Self.changedNotification)
        }
        return hiddenClients()
    }

    func canWrite() -> Bool {
        let wrote = Self.defaults(["write", Self.domain, Self.probeKey, "-bool", "true"]) != nil
        if wrote { _ = Self.defaults(["delete", Self.domain, Self.probeKey]) }
        return wrote
    }

    func detectedClients() -> [LiveActivityClient] {
        LiveActivityClient.parse(Self.savedSettings()?["DisplayInUseState"] as? Data)
    }

    /// Runs `defaults` and returns what it printed, or `nil` if it failed.
    private static func defaults(_ arguments: [String]) -> Data? {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/defaults")
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? data : nil
    }
}
