import AppKit
import SwiftUI

/// A brief note near the bottom of the screen: "Press ⌘Q again to quit Safari".
final class QuitHint {
    private var panel: NSPanel?
    private var hide: Task<Void, Never>?

    func show(appName: String) {
        hide?.cancel()
        let view = Text("Press ⌘Q again to quit \(appName)")
            .font(.system(size: 15, weight: .medium))
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .glassEffect(.regular, in: .capsule)
            .padding(24)
        let host = NSHostingView(rootView: view)
        let panel = self.panel ?? Self.makePanel()
        panel.contentView = host
        let size = host.fittingSize
        let screen = NSScreen.main?.visibleFrame ?? .zero
        panel.setFrame(
            NSRect(x: screen.midX - size.width / 2, y: screen.minY + 80, width: size.width, height: size.height),
            display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        self.panel = panel
        hide = Task { [weak self] in
            try? await Task.sleep(for: .seconds(TweakRules.quitWindow))
            guard !Task.isCancelled else { return }
            await NSAnimationContext.runAnimationGroup { $0.duration = 0.2; self?.panel?.animator().alphaValue = 0 }
            if !Task.isCancelled { self?.panel?.orderOut(nil) }
        }
    }

    func dismiss() {
        hide?.cancel()
        panel?.orderOut(nil)
    }

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isReleasedWhenClosed = false
        return panel
    }
}
