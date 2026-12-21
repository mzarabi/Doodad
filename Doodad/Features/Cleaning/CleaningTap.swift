import AppKit
import ApplicationServices

/// An event tap that throws away input while the keyboard is being cleaned. Needs Accessibility.
final class CleaningTap {
    private var locksPointer = false
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    func start(locksPointer: Bool) -> Bool {
        stop()
        self.locksPointer = locksPointer
        let mask = CleaningFilter.types(locksPointer: locksPointer).reduce(CGEventMask(0)) { $0 | (1 << $1) }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: cleaningTapCallback,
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
    }

    /// Returns `true` to swallow the event.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // Re-enabling a tap after Accessibility is revoked can stall input.
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        let subtype = type.rawValue == CleaningFilter.systemDefined
            ? NSEvent(cgEvent: event).map { Int($0.subtype.rawValue) } : nil
        return CleaningFilter.swallows(type: type.rawValue, subtype: subtype, locksPointer: locksPointer)
    }
}

nonisolated private func cleaningTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<CleaningTap>.fromOpaque(refcon).takeUnretainedValue()
    // The tap's run loop source is on the main run loop, so this runs on the main thread.
    nonisolated(unsafe) let input = event
    let swallow = MainActor.assumeIsolated { tap.handle(type, input) }
    return swallow ? nil : Unmanaged.passUnretained(event)
}
