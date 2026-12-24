import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var terminationSignal: DispatchSourceSignal?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !ProcessInfo.processInfo.isTesting else { return }
        quitCleanlyOnSIGTERM()
        model.start()
        statusItem = StatusItemController(model: model)
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !ProcessInfo.processInfo.isTesting else { return }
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
            ("Clean Keyboard", #selector(cleanKeyboard)),
        ] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        let awake = menu.addItem(withTitle: "Keep Awake", action: #selector(toggleKeepAwake), keyEquivalent: "")
        awake.target = self
        awake.state = model.keepAwake.isOn ? .on : .off
        return menu
    }

    @objc private func pickColor() { model.colorPicker.pick() }
    @objc private func showClipboard() { model.clipboard.showPanel() }
    @objc private func cleanKeyboard() { model.cleaning.start() }
    @objc private func toggleKeepAwake() { model.toggleKeepAwake() }
}

extension ProcessInfo {
    /// Unit tests run inside the app. They must not remap keys or touch the clipboard and its history.
    nonisolated var isTesting: Bool { environment["XCTestConfigurationFilePath"] != nil }
}
