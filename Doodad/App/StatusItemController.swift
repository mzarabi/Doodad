import AppKit
import SwiftUI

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
        menu.addItem(keepAwakeItem())
        menu.addItem(.separator())
        add(to: menu, "Pick Color", #selector(pickColor))
        add(to: menu, "Clipboard History", #selector(showClipboard)).isEnabled = model.preferences.clipboardEnabled
        add(to: menu, "Clean Keyboard", #selector(cleanKeyboard))
        menu.addItem(.separator())
        add(to: menu, "Settings…", #selector(showSettings), key: ",")
        menu.addItem(.separator())
        add(to: menu, "Quit Doodad", #selector(quit), key: "q")
    }

    private func keepAwakeItem() -> NSMenuItem {
        let view = KeepAwakeMenuView(keepAwake: model.keepAwake, defaultDuration: model.preferences.keepAwakeDuration)
        let host = NSHostingView(rootView: view)
        host.frame.size = host.fittingSize
        let entry = NSMenuItem()
        entry.view = host
        return entry
    }

    @discardableResult
    private func add(to menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }

    @objc private func requestAccess() { model.access.requestAccess() }
    @objc private func pickColor() { model.colorPicker.pick() }
    @objc private func showClipboard() { model.clipboard.showPanel() }
    @objc private func cleanKeyboard() { model.cleaning.start() }
    @objc private func showSettings() { model.showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}
