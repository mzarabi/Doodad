import AppKit
import ApplicationServices
import CoreGraphics

/// An active event tap for key presses, shared by every keyboard tweak. Changes presses in place rather
/// than posting new ones, so the app sees one ordinary key. Needs Accessibility.
final class TweaksTap {
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var rules = TweakRules()
    /// Presses that were changed or dropped, by key code, so the release gets the same treatment.
    private var handled: [Int64: TweakAction] = [:]

    var enabled: Set<Tweak> = []
    var onAskToQuit: ((String) -> Void)?

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        if isRunning { return true }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: tweaksTapCallback,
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
        rules = TweakRules()
        handled = [:]
    }

    /// Returns true when the press should be dropped instead of delivered.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // Releases may have been missed, and a stale one would be changed wrongly.
            handled = [:]
            // Re-enabling a tap after Accessibility is revoked can stall input.
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyUp {
            guard let action = handled.removeValue(forKey: keyCode) else { return false }
            return apply(action == .askToQuit ? .swallow : action, to: event, appName: nil)
        }
        guard type == .keyDown, !enabled.isEmpty else { return false }

        let flags = event.flags.intersection(TweakKey.relevantFlags)
        // Every tweak needs ⌘ alone, or no modifier at all, so most presses end here without any work.
        guard flags.isEmpty || flags == .maskCommand else { return false }
        let key = TweakKey(
            keyCode: keyCode,
            character: flags.isEmpty ? nil : KeyboardLayout.character(for: CGKeyCode(keyCode)),
            flags: flags,
            isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        let app = NSWorkspace.shared.frontmostApplication
        let processID = app?.processIdentifier ?? 0
        let context = TweakContext(
            isFinder: app?.bundleIdentifier == Tweak.finderBundleID,
            processID: processID,
            now: ProcessInfo.processInfo.systemUptime,
            pasteboardChangeCount: NSPasteboard.general.changeCount,
            isEditingText: { FocusProbe.isEditingText(processID: processID) })

        let action = rules.decide(key, in: context, enabled: enabled)
        if action == .cut { settleCutSoon() }
        if action != .pass { handled[keyCode] = action }
        return apply(action, to: event, appName: app?.localizedName)
    }

    private func apply(_ action: TweakAction, to event: CGEvent, appName: String?) -> Bool {
        switch action {
        case .pass:
            return false
        case .swallow:
            return true
        case .askToQuit:
            onAskToQuit?(appName ?? "this app")
            return true
        case .cut:
            event.setIntegerValueField(.keyboardEventKeycode, value: Int64(KeyboardLayout.keyCode(typing: "c") ?? 8))
            return false
        case .moveHere:
            event.flags.formUnion(.maskAlternate)
            return false
        case .trash:
            event.flags.formUnion(.maskCommand)
            return false
        }
    }

    /// Finder writes the copy a moment after the key, so the clipboard is read once it has had time to.
    private func settleCutSoon() {
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            self?.rules.settleCut(at: NSPasteboard.general.changeCount)
        }
    }
}

nonisolated private func tweaksTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<TweaksTap>.fromOpaque(refcon).takeUnretainedValue()
    // The tap's run loop source is on the main run loop, so this runs on the main thread.
    nonisolated(unsafe) let input = event
    let drop = MainActor.assumeIsolated { tap.handle(type, input) }
    return drop ? nil : Unmanaged.passUnretained(event)
}
