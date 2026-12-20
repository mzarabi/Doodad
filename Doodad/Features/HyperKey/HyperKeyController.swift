import AppKit
import IOKit
import IOKit.hidsystem

/// Keeps the key mapping and the event tap in step with the settings.
final class HyperKeyController {
    private let remapper = KeyRemapper()
    private let tap = HyperKeyTap()
    private let keyboards = KeyboardWatcher()
    private var configuration: HyperKeyConfiguration?
    private var wakeObserver: NSObjectProtocol?

    /// `nil` turns the hyper key off and restores the key.
    func apply(_ configuration: HyperKeyConfiguration?) {
        watchForChanges()
        self.configuration = configuration
        tap.configuration = configuration
        guard let configuration, tap.start() else {
            tap.stop()
            remapper.apply(nil)
            return
        }
        // Once remapped, Caps Lock can no longer be switched off from the keyboard.
        if configuration.source == .capsLock { turnOffCapsLock() }
        remapper.apply(configuration.source)
    }

    func stop() {
        configuration = nil
        tap.stop()
        remapper.apply(nil)
    }

    /// Keyboards that reconnect, and sometimes waking from sleep, lose the mapping.
    private func watchForChanges() {
        guard wakeObserver == nil else { return }
        keyboards.onConnect = { [weak self] in self?.reapplySoon() }
        keyboards.start()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reapplySoon() }
        }
    }

    private func reapplySoon() {
        Task { [weak self] in
            // A new keyboard takes a moment to accept properties.
            try? await Task.sleep(for: .seconds(1))
            guard let self, let source = self.configuration?.source, self.tap.isRunning else { return }
            self.remapper.apply(source)
        }
    }

    private func turnOffCapsLock() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connection) == KERN_SUCCESS else { return }
        defer { IOServiceClose(connection) }
        IOHIDSetModifierLockState(connection, Int32(kIOHIDCapsLockState), false)
    }
}
