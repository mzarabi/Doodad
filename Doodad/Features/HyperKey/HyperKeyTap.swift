import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics

/// An active event tap that swallows F18 (the remapped hyper key) and adds the chosen modifiers
/// to whatever is pressed while it's held. Needs Accessibility.
final class HyperKeyTap {
    var configuration: HyperKeyConfiguration?

    private var state = HyperState()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        if isRunning { return true }
        let types: [CGEventType] = [
            .keyDown, .keyUp, .flagsChanged,
            .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged,
            .scrollWheel,
        ]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: hyperKeyTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        runLoopSource = source
        return true
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        state.reset()
    }

    /// Returns `true` to swallow the event. Other events may have modifiers added in place.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // The key's release may have been missed.
            state.reset()
            // Re-enabling a tap after Accessibility is revoked can stall input.
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard let configuration else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        let isHyperKey = (type == .keyDown || type == .keyUp)
            && event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_F18)

        if isHyperKey {
            if type == .keyDown {
                state.press(at: now, isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
            } else if state.release(at: now), configuration.tapAction == .escape {
                postEscape()
            }
            return true
        }

        switch type {
        case .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel:
            state.use()
        default:
            break
        }
        // Real modifier presses are left as they are, or apps would think ours stayed down.
        if state.isHeld && type != .flagsChanged { event.flags.formUnion(configuration.flags) }
        return false
    }

    private func postEscape() {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_Escape), keyDown: down)
            event?.flags = []
            event?.post(tap: .cgSessionEventTap)
        }
    }
}

nonisolated private func hyperKeyTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<HyperKeyTap>.fromOpaque(refcon).takeUnretainedValue()
    // The tap's run loop source is on the main run loop, so this runs on the main thread.
    nonisolated(unsafe) let input = event
    let swallow = MainActor.assumeIsolated { tap.handle(type, input) }
    return swallow ? nil : Unmanaged.passUnretained(event)
}
