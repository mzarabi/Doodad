import AppKit
import Darwin
import SwiftUI

/// A sidebar Settings window. It's managed from AppKit so it can be opened from anywhere
/// (menu bar, Dock menu, re-launch).
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let navigation = SettingsNavigation()
    var onVisibilityChange: (Bool) -> Void = { _ in }

    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        let window = NSWindow(contentViewController: Self.makeHost(model: model, navigation: navigation))
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .visible
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.titlebarAppearsTransparent = false
        window.isMovableByWindowBackground = false
        window.setContentSize(NSSize(width: 860, height: 580))
        window.contentMinSize = NSSize(width: 760, height: 480)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("DoodadSettings")
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private static func makeHost(model: AppModel, navigation: SettingsNavigation) -> NSHostingController<SettingsRootView> {
        let host = NSHostingController(rootView: SettingsRootView(model: model, navigation: navigation))
        host.sizingOptions = []
        return host
    }

    func show(tab: SettingsTab? = nil) {
        if let tab { navigation.selection = tab }
        guard let window else { return }
        if window.contentViewController == nil {
            // The view tree is dropped on close to free its memory; rebuild it, keeping the window size.
            let size = window.contentLayoutRect.size
            window.contentViewController = Self.makeHost(model: model, navigation: navigation)
            window.setContentSize(size)
        }
        if !window.isVisible { window.center() }
        showWindow(nil)
        NSApp.activate()
        onVisibilityChange(true)
    }

    func windowWillClose(_ notification: Notification) {
        onVisibilityChange(false)
        // Release the SwiftUI view graph while Settings is closed; deferred so AppKit finishes closing first.
        DispatchQueue.main.async { [weak self] in
            guard let window = self?.window, !window.isVisible else { return }
            window.contentViewController = nil
            // The freed view graph stays resident in malloc's pages; hand them back to the system.
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) {
                _ = malloc_zone_pressure_relief(nil, 0)
            }
        }
    }
}
