import ApplicationServices
import CoreGraphics

/// An active event tap for the scroll wheel: turns its direction around, and changes what a held key does.
/// Trackpads are left alone. Needs Accessibility.
final class ScrollTap {
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var configuration = ScrollConfiguration.off

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        if isRunning { return true }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1 << CGEventType.scrollWheel.rawValue),
            callback: scrollTapCallback,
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

    /// Changes the event in place. Returns true when the event should be dropped instead of delivered.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // Re-enabling a tap after Accessibility is revoked can stall input.
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard type == .scrollWheel,
              ScrollTransform.isWheel(
                continuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0,
                scrollPhase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
                momentumPhase: event.getIntegerValueField(.scrollWheelEventMomentumPhase))
        else { return false }

        let original = Self.deltas(of: event)
        let action = ScrollTransform.modifier(for: event.flags, in: configuration)
        // Zoom reads the wheel's own movement, so the distance setting only changes normal scrolling.
        if action == .zoom {
            zoom(steps: ScrollTransform.zoomSteps(configuration.reverse ? original.negated : original))
            return true
        }

        var deltas = ScrollTransform.fixed(original, to: configuration.distance)
        if deltas != original, let continuous = configuration.distance.continuous {
            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: continuous ? 1 : 0)
        }
        if configuration.reverse { deltas = deltas.negated }
        if let action, let factor = action.factor {
            deltas = ScrollTransform.scaled(deltas, by: factor)
            // Without this, apps would also treat the held key as their own scroll modifier.
            event.flags.remove(action.key)
        }
        Self.write(deltas, to: event)
        return false
    }

    private static func deltas(of event: CGEvent) -> ScrollDeltas {
        ScrollDeltas(
            lineVertical: event.getIntegerValueField(.scrollWheelEventDeltaAxis1),
            lineHorizontal: event.getIntegerValueField(.scrollWheelEventDeltaAxis2),
            pointVertical: event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1),
            pointHorizontal: event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2),
            fixedVertical: event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1),
            fixedHorizontal: event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2))
    }

    private static func write(_ deltas: ScrollDeltas, to event: CGEvent) {
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: deltas.lineVertical)
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: deltas.lineHorizontal)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: deltas.pointVertical)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: deltas.pointHorizontal)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: deltas.fixedVertical)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: deltas.fixedHorizontal)
    }

    /// ⌘+ for scrolling up and ⌘− for scrolling down.
    private func zoom(steps: Int) {
        guard steps != 0 else { return }
        let keys = ZoomKeys.current()
        let key = steps > 0 ? keys.zoomIn : keys.zoomOut
        for _ in 0..<abs(steps) {
            for down in [true, false] {
                let press = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
                press?.flags = .maskCommand
                press?.post(tap: .cgSessionEventTap)
            }
        }
    }
}

nonisolated private func scrollTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<ScrollTap>.fromOpaque(refcon).takeUnretainedValue()
    // The tap's run loop source is on the main run loop, so this runs on the main thread.
    nonisolated(unsafe) let input = event
    let drop = MainActor.assumeIsolated { tap.handle(type, input) }
    return drop ? nil : Unmanaged.passUnretained(event)
}
