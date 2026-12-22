import AppKit
import Observation

/// Hides the "accessing keyboard and mouse" Live Activity (macOS 27.3 and later) for the apps you pick.
/// The list lives in macOS, so what this shows is always what macOS has saved.
@Observable
final class LiveActivityController {
    /// Whether macOS lets Doodad edit the settings file. `unknown` until the first check.
    private(set) var access = Access.unknown
    /// Why the last change couldn't be saved.
    private(set) var message: String?
    /// Apps macOS has seen using the keyboard or mouse lately.
    private(set) var clients: [LiveActivityClient] = []
    /// The apps macOS has hidden from the indicator, as saved.
    private(set) var hidden: [String] = []
    /// Apps seen before, so one that isn't running now still has its name and icon.
    private(set) var known: [String: LiveActivityClient]

    nonisolated enum Access: Sendable { case unknown, allowed, needed }

    static var isSupported: Bool { SystemLiveActivityStore.isSupported }

    /// The file macOS keeps the setting in. Writing to it needs the person's say-so.
    static let settingsFile = URL(filePath: NSHomeDirectory())
        .appending(path: "Library/Preferences/com.apple.universalaccess.plist", directoryHint: .notDirectory)

    @ObservationIgnored private let store: any LiveActivityStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let queue = DispatchQueue(label: "dev.zarabi.Doodad.liveActivity", qos: .utility)
    @ObservationIgnored private var scopedURL: URL?

    private static let bookmarkKey = "liveActivityAccessBookmark"
    private static let knownKey = "liveActivityKnownClients"

    init(store: any LiveActivityStore = SystemLiveActivityStore(), defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
        known = defaults.data(forKey: Self.knownKey)
            .flatMap { try? JSONDecoder().decode([String: LiveActivityClient].self, from: $0) } ?? [:]
    }

    // MARK: - Access

    /// Uses the access that was given in an earlier run.
    func restoreAccess() {
        guard scopedURL == nil, let data = defaults.data(forKey: Self.bookmarkKey) else { return }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, bookmarkDataIsStale: &stale),
              url.startAccessingSecurityScopedResource()
        else { return }
        scopedURL = url
        if stale, let fresh = try? url.bookmarkData(options: .withSecurityScope) {
            defaults.set(fresh, forKey: Self.bookmarkKey)
        }
    }

    /// Asks the person to point at the settings file, which gives Doodad access to just that file.
    func requestAccess() {
        let target = Self.settingsFile
        let delegate = SingleFilePanelDelegate(path: target.path)
        let panel = NSOpenPanel()
        panel.delegate = delegate
        panel.title = "Allow Access to Indicator Settings"
        panel.message = "macOS keeps the keyboard and mouse indicator's settings in “\(target.lastPathComponent)”. "
            + "Select it, then click Allow. Doodad will only change which apps are hidden, and can't open anything else."
        panel.prompt = "Allow"
        panel.showsHiddenFiles = true
        panel.directoryURL = target
        NSApp.activate()
        guard panel.runModal() == .OK, panel.url?.standardizedFileURL.path == target.path,
              let bookmark = try? target.bookmarkData(options: .withSecurityScope)
        else { return }
        defaults.set(bookmark, forKey: Self.bookmarkKey)
        scopedURL?.stopAccessingSecurityScopedResource()
        scopedURL = nil
        restoreAccess()
        refreshAccess()
        refresh()
    }

    /// Checks whether macOS accepts writes now, for the settings page.
    func refreshAccess() {
        guard Self.isSupported else { return }
        let store = store
        queue.async { [weak self] in
            let writable = store.canWrite()
            Task { @MainActor in self?.access = writable ? .allowed : .needed }
        }
    }

    /// Looks again at which apps macOS is tracking and which it has hidden, for the settings page.
    func refresh() {
        guard Self.isSupported else { return }
        let store = store
        let known = known
        queue.async { [weak self] in
            let found = store.detectedClients()
            let saved = store.hiddenClients()
            var learned = known
            for client in found { learned[client.id] = client }
            // A hidden app that isn't running has no name yet, so look it up once.
            for id in saved ?? [] where learned[id] == nil {
                if let client = LiveActivityClient.locate(bundleID: id) { learned[id] = client }
            }
            Task { @MainActor in
                guard let self else { return }
                if self.clients != found { self.clients = found }
                if let saved, self.hidden != saved { self.hidden = saved }
                if self.known != learned {
                    self.known = learned
                    self.defaults.set(try? JSONEncoder().encode(learned), forKey: Self.knownKey)
                }
            }
        }
    }

    // MARK: - Hiding

    /// Hides or shows the apps right away, then shows what macOS really saved.
    func setHidden(_ hide: Bool, ids: [String]) {
        guard Self.isSupported, !ids.isEmpty else { return }
        hidden = LiveActivityList.updated(hidden, ids: ids, hidden: hide)
        let store = store
        queue.async { [weak self] in
            let change = Self.change(hide, ids: ids, store: store)
            Task { @MainActor in
                guard let self else { return }
                if let hidden = change.hidden { self.hidden = hidden }
                if let access = change.access { self.access = access }
                self.message = change.message
            }
        }
    }

    nonisolated struct Change: Sendable, Equatable {
        /// The saved list afterwards, or `nil` if it couldn't be read.
        var hidden: [String]?
        /// `nil` when nothing needed changing, so nothing was learned.
        var access: Access?

        /// What to tell the person, if something went wrong.
        var message: String? {
            if hidden == nil { return "Couldn't read the saved setting, so nothing was changed." }
            if access == .needed { return "macOS didn't save the change. Allow Doodad to edit its settings file." }
            return nil
        }
    }

    /// Makes the change and checks that macOS kept it. Runs off the main thread.
    nonisolated static func change(_ hide: Bool, ids: [String], store: any LiveActivityStore) -> Change {
        guard let before = store.hiddenClients() else { return Change(hidden: nil, access: nil) }
        let pending = ids.filter { before.contains($0) != hide }
        guard !pending.isEmpty else { return Change(hidden: before, access: nil) }
        guard let after = store.setHidden(hide, ids: pending) else { return Change(hidden: nil, access: nil) }
        let refused = pending.contains { after.contains($0) != hide }
        return Change(hidden: after, access: refused ? .needed : .allowed)
    }
}

/// Lets the open panel pick one file and nothing else.
private final class SingleFilePanelDelegate: NSObject, NSOpenSavePanelDelegate {
    private let path: String

    init(path: String) { self.path = path }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        url.standardizedFileURL.path == path || path.hasPrefix(url.standardizedFileURL.path + "/")
    }
}
