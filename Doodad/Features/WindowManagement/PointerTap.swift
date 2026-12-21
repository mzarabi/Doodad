import ApplicationServices
import CoreGraphics

/// Watches the pointer and modifiers. It only listens, so it can't slow the pointer down.
/// Needs Accessibility.
final class PointerTap {
    var onUpdate: (PointerDragState.Update) -> Void = { _ in }

    private var configuration: PointerDragConfiguration?
    private var state = PointerDragState()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    func start(_ configuration: PointerDragConfiguration) -> Bool {
        stop()
        self.configuration = configuration
        let types: [CGEventType] = [.flagsChanged, .mouseMoved, .leftMouseDown, .rightMouseDown, .keyDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: pointerTapCallback,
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
        configuration = nil
        state.reset()
    }

    func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            state.reset()
            // Re-enabling a tap after Accessibility is revoked can stall input.
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        let input: PointerDragState.Input? = switch type {
        case .flagsChanged: .flags
        case .mouseMoved: .move
        case .leftMouseDown, .rightMouseDown: .down
        case .keyDown: .key
        default: nil
        }
        guard let input, let configuration else { return }
        if let update = state.handle(input, flags: event.flags, at: event.location, with: configuration) { onUpdate(update) }
    }
}

nonisolated private func pointerTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<PointerTap>.fromOpaque(refcon).takeUnretainedValue()
    // The tap's run loop source is on the main run loop, so this runs on the main thread.
    nonisolated(unsafe) let input = event
    MainActor.assumeIsolated { tap.handle(type, input) }
    return Unmanaged.passUnretained(event)
}
