import AppKit
import ApplicationServices

/// Moves and resizes the frontmost app's focused window. Needs Accessibility.
final class WindowController {
    /// An app that has hung mustn't hang Doodad, which also handles the hyper key's events.
    private static let timeout: Float = 0.5

    private var last: (window: AXUIElement, placement: WindowGeometry.Placement)?

    /// With `cycles`, repeating a half or quarter steps through other sizes.
    func perform(_ action: WindowAction, cycles: Bool) {
        guard let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
            let window = focusedWindow(of: app.processIdentifier)
        else { return }

        if action == .fullScreen {
            let value: CFBoolean = isFullScreen(window) ? kCFBooleanFalse : kCFBooleanTrue
            AXUIElementSetAttributeValue(window, "AXFullScreen" as CFString, value)
            return
        }

        guard !isFullScreen(window),
            let frame = frame(of: window),
            let primary = NSScreen.screens.first
        else { return }

        let screens = NSScreen.screens.map {
            WindowGeometry.flipped($0.visibleFrame, primaryHeight: primary.frame.height)
        }
        let previous = last.flatMap { CFEqual($0.window, window) ? $0.placement : nil }
        let step = cycles ? WindowGeometry.step(for: action, window: frame, after: previous) : 0
        guard let target = WindowGeometry.target(action, window: frame, screens: screens, step: step) else { return }

        var resizable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &resizable)
        // A fixed-size window can still be centered or sent to another display.
        guard resizable.boolValue || [.center, .previousDisplay, .nextDisplay].contains(action) else { return }

        setPosition(target.origin, of: window)
        if resizable.boolValue {
            setSize(target.size, of: window)
            // The first move may have been held back by the old size.
            setPosition(target.origin, of: window)
        }

        // Apps with a minimum size can end up hanging off the screen.
        guard let result = self.frame(of: window) else { return }
        let screen = screens[WindowGeometry.screenIndex(of: target, in: screens)]
        let nudged = WindowGeometry.nudged(result, into: screen)
        if nudged.origin != result.origin { setPosition(nudged.origin, of: window) }
        last = self.frame(of: window).map { (window, .init(action: action, step: step, frame: $0)) }
    }

    private func focusedWindow(of pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, Self.timeout)
        guard let value = attribute(kAXFocusedWindowAttribute, of: app),
            CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let window = unsafeDowncast(value, to: AXUIElement.self)
        AXUIElementSetMessagingTimeout(window, Self.timeout)
        return window
    }

    private func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func isFullScreen(_ window: AXUIElement) -> Bool {
        attribute("AXFullScreen", of: window) as? Bool ?? false
    }

    private func frame(of window: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard read(kAXPositionAttribute, of: window, .cgPoint, into: &origin),
            read(kAXSizeAttribute, of: window, .cgSize, into: &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private func read<T>(_ name: String, of element: AXUIElement, _ type: AXValueType, into result: inout T) -> Bool {
        guard let value = attribute(name, of: element), CFGetTypeID(value) == AXValueGetTypeID() else { return false }
        return AXValueGetValue(unsafeDowncast(value, to: AXValue.self), type, &result)
    }

    private func setPosition(_ position: CGPoint, of window: AXUIElement) {
        var position = position
        guard let value = AXValueCreate(.cgPoint, &position) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
    }

    private func setSize(_ size: CGSize, of window: AXUIElement) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
    }
}
