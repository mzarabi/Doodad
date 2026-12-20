import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var terminationSignal: DispatchSourceSignal?

    /// Unit tests run inside the app. They must not remap keys or watch the clipboard.
    private var isTesting: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isTesting else { return }
        quitCleanlyOnSIGTERM()
        model.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !isTesting else { return }
        model.stop()
    }

    /// `pkill` (as `make run` uses) would otherwise skip `applicationWillTerminate` and leave the
    /// key mapping behind.
    private func quitCleanlyOnSIGTERM() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        source.resume()
        terminationSignal = source
    }

    /// Launching the app again (Finder, Spotlight) opens Settings. That's the way back in when
    /// the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.showSettings()
        return true
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        for (title, action) in [
            ("Pick Color", #selector(pickColor)),
            ("Clipboard History", #selector(showClipboard)),
        ] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        return menu
    }

    @objc private func pickColor() { model.colorPicker.pick() }
    @objc private func showClipboard() { model.clipboard.showPanel() }
}
