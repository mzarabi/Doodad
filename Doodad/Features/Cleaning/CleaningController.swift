import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Observation
import SwiftUI

/// Locks the keyboard for a while so it can be wiped, with a countdown that always unlocks it.
@Observable
final class CleaningController {
    private(set) var isLocked = false
    private(set) var secondsLeft = 0
    private(set) var locksPointer = false

    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let access: AccessMonitor
    @ObservationIgnored private let tap = CleaningTap()
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var panels: [NSPanel] = []
    @ObservationIgnored private var observers: [(NotificationCenter, any NSObjectProtocol)] = []
    @ObservationIgnored private var capsLockWasOn = false

    init(preferences: Preferences, access: AccessMonitor) {
        self.preferences = preferences
        self.access = access
    }

    func start() {
        guard run == nil else { return }
        guard AXIsProcessTrusted() else {
            access.requestAccess()
            return
        }
        run = Task { [weak self] in
            // Locking while a key or button is down would swallow its release and leave it stuck.
            var waits = 0
            while Self.isInputHeld {
                waits += 1
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
                if waits > 100 {
                    self?.stop()
                    self?.showFailure("A modifier key or mouse button stayed down. Let go and try again.")
                    return
                }
            }
            await self?.lock()
        }
    }

    func stop() {
        run?.cancel()
        run = nil
        tap.stop()
        isLocked = false
        guard !observers.isEmpty else { return }
        for (center, observer) in observers { center.removeObserver(observer) }
        observers = []
        closePanels()
        CapsLock.isOn = capsLockWasOn
    }

    private static var isInputHeld: Bool {
        let modifiers: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
        return !CGEventSource.flagsState(.combinedSessionState).isDisjoint(with: modifiers)
            || CGEventSource.buttonState(.combinedSessionState, button: .left)
    }

    private func lock() async {
        // While a password field has the keyboard, taps see no keys, so nothing would be locked.
        guard !IsSecureEventInputEnabled() else {
            stop()
            showFailure("Secure input is on. Close any password field, or turn off Secure Keyboard Entry in your terminal, then try again.")
            return
        }
        locksPointer = preferences.cleaningLocksPointer
        guard tap.start(locksPointer: locksPointer) else {
            stop()
            showFailure("Check that Doodad has Accessibility in System Settings.")
            return
        }
        isLocked = true
        capsLockWasOn = CapsLock.isOn
        let duration = preferences.cleaningDuration.seconds
        secondsLeft = duration
        showPanels()
        watchForInterruptions()

        let end = ContinuousClock.now + .seconds(duration)
        while ContinuousClock.now < end {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
            if !AXIsProcessTrusted() || IsSecureEventInputEnabled() { break }
            let left = Int((end - ContinuousClock.now) / .seconds(1) + 0.999)
            if left != secondsLeft { secondsLeft = max(left, 0) }
        }
        stop()
    }

    private func showFailure(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "The keyboard couldn't be locked"
        alert.informativeText = message
        NSApp.activate()
        alert.runModal()
    }

    /// Sleeping or switching user ends it, and a new display gets covered too.
    private func watchForInterruptions() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            let observer = workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
            }
            observers.append((workspace, observer))
        }
        let screens = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.showPanels() }
        }
        observers.append((.default, screens))
    }

    private func showPanels() {
        closePanels()
        panels = NSScreen.screens.map { screen in
            let panel = NSPanel(
                contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered, defer: false)
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            panel.contentView = ClickThroughHostingView(rootView: CleaningView(cleaning: self))
            panel.setFrame(screen.frame, display: true)
            panel.orderFrontRegardless()
            return panel
        }
    }

    private func closePanels() {
        for panel in panels { panel.close() }
        panels = []
    }
}

/// Lets the first click on Done count, though Doodad isn't the active app.
private final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
