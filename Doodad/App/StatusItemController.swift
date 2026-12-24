import AppKit

final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init()
        item.button?.imagePosition = .imageOnly
        item.button?.setAccessibilityLabel("Doodad")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        render()
    }

    private func render() {
        let (needsPermission, visible, icon) = withObservationTracking {
            (model.needsPermission, model.preferences.showsMenuBar, model.menuBarIcon.image)
        } onChange: { [weak self] in
            Task { @MainActor in self?.render() }
        }
        if item.isVisible != visible { item.isVisible = visible }
        if needsPermission {
            let warning = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Doodad needs attention")
            warning?.isTemplate = true
            item.button?.image = warning
        } else {
            item.button?.image = icon
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if model.needsPermission {
            let allow = add(to: menu, "Allow Accessibility…", #selector(requestAccess))
            allow.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
            menu.addItem(.separator())
        }
        add(to: menu, "Pick Color", #selector(pickColor))
        add(to: menu, "Clipboard History", #selector(showClipboard)).isEnabled = model.preferences.clipboardEnabled
        menu.addItem(withTitle: "Keep Awake", action: nil, keyEquivalent: "").submenu = keepAwakeMenu()
        add(to: menu, "Clean Keyboard", #selector(cleanKeyboard))
        add(to: menu, "Settings…", #selector(showSettings), key: ",")
        menu.addItem(.separator())
        add(to: menu, "Quit Doodad", #selector(quit), key: "q")
    }

    private func keepAwakeMenu() -> NSMenu {
        let keepAwake = model.keepAwake
        let menu = NSMenu()
        for duration in KeepAwakeDuration.allCases {
            let entry = add(to: menu, duration.title, #selector(toggleDuration(_:)))
            entry.representedObject = duration
            entry.state = keepAwake.active == duration ? .on : .off
        }
        menu.addItem(.separator())
        if let endsAt = keepAwake.endsAt {
            addNote(to: menu, "On until \(endsAt.formatted(date: .omitted, time: .shortened))")
        } else if let message = keepAwake.message {
            addNote(to: menu, message)
        }
        add(to: menu, "Turn Off", #selector(turnOff)).isEnabled = keepAwake.isOn
        return menu
    }

    @discardableResult
    private func add(to menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }

    private func addNote(to menu: NSMenu, _ text: String) {
        menu.addItem(withTitle: text, action: nil, keyEquivalent: "").isEnabled = false
    }

    @objc private func requestAccess() { model.access.requestAccess() }
    @objc private func pickColor() { model.colorPicker.pick() }
    @objc private func showClipboard() { model.clipboard.showPanel() }
    @objc private func cleanKeyboard() { model.cleaning.start() }
    @objc private func showSettings() { model.showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func turnOff() { model.keepAwake.stop() }

    @objc private func toggleDuration(_ sender: NSMenuItem) {
        guard let duration = sender.representedObject as? KeepAwakeDuration else { return }
        if model.keepAwake.active == duration {
            model.keepAwake.stop()
        } else {
            model.keepAwake.start(duration)
        }
    }
}
